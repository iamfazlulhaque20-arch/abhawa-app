"""
ABHAWA (আবহাওয়া) Python Backend Alert Engine
Evaluates weather, rain, thunderstorm, earthquake, and Bay of Bengal cyclone alerts
for active Supabase subscribers and dispatches Bengali SMS via SMSGate Cloud API.
"""

import argparse
import datetime
import math
import os
import sys
import time
from typing import Any, Dict, List, Optional, Tuple

import requests
from supabase import Client, create_client

SUPABASE_URL = os.environ.get("SUPABASE_URL", "")
SUPABASE_SERVICE_KEY = os.environ.get("SUPABASE_SERVICE_KEY", "")
SMS_GATEWAY_URL = os.environ.get(
    "SMS_GATEWAY_URL", "https://api.sms-gate.app/3rdparty/v1/message"
)
SMS_GATEWAY_USER = os.environ.get("SMS_GATEWAY_USER", "")
SMS_GATEWAY_PASSWORD = os.environ.get("SMS_GATEWAY_PASSWORD", "")

# In-memory coordinate cache for Open-Meteo responses: {(lat_2dp, lon_2dp): dict}
_weather_cache: Dict[Tuple[float, float], Dict[str, Any]] = {}


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    d_lat = math.radians(lat2 - lat1)
    d_lon = math.radians(lon2 - lon1)
    a = (
        math.sin(d_lat / 2) ** 2
        + math.cos(math.radians(lat1))
        * math.cos(math.radians(lat2))
        * math.sin(d_lon / 2) ** 2
    )
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def get_open_meteo(lat: float, lon: float) -> Optional[Dict[str, Any]]:
    key = (round(lat, 2), round(lon, 2))
    if key in _weather_cache:
        return _weather_cache[key]

    url = (
        "https://api.open-meteo.com/v1/forecast"
        f"?latitude={key[0]}&longitude={key[1]}"
        "&current=weather_code,pressure_msl"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
        "&timezone=Asia%2FDhaka&forecast_days=2"
    )
    try:
        resp = requests.get(url, timeout=15)
        if resp.status_code == 200:
            data = resp.json()
            _weather_cache[key] = data
            return data
    except Exception as exc:
        print(f"[WARN] Open-Meteo fetch failed for {key}: {exc}")
    return None


def fetch_recent_earthquakes() -> List[Dict[str, Any]]:
    start = (
        datetime.datetime.now(datetime.timezone.utc)
        - datetime.timedelta(minutes=30)
    ).isoformat()
    url = (
        "https://earthquake.usgs.gov/fdsnws/event/1/query"
        f"?format=geojson&starttime={start}&minmagnitude=4.0"
        "&minlatitude=15&maxlatitude=28&minlongitude=80&maxlongitude=98"
    )
    try:
        resp = requests.get(url, timeout=15)
        if resp.status_code == 200:
            return resp.json().get("features", [])
    except Exception as exc:
        print(f"[WARN] USGS Earthquake fetch failed: {exc}")
    return []


def fetch_gdacs_cyclones() -> List[Dict[str, Any]]:
    url = "https://www.gdacs.org/gdacsapi/api/events/geteventlist/SEARCH?eventlist=TC"
    active = []
    cutoff_utc = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(hours=12)
    try:
        resp = requests.get(url, timeout=15)
        if resp.status_code == 200:
            for feat in resp.json().get("features", []):
                props = feat.get("properties", {})
                is_current = props.get("iscurrent")
                if str(is_current).lower() != "true":
                    continue

                todate_str = props.get("todate")
                if todate_str:
                    try:
                        todate_dt = datetime.datetime.fromisoformat(
                            str(todate_str).replace("Z", "+00:00")
                        )
                        if todate_dt.tzinfo is None:
                            todate_dt = todate_dt.replace(tzinfo=datetime.timezone.utc)
                        if todate_dt < cutoff_utc:
                            continue
                    except ValueError:
                        pass

                coords = feat.get("geometry", {}).get("coordinates", [])
                if len(coords) >= 2:
                    lon, lat = float(coords[0]), float(coords[1])
                    if 10.0 <= lat <= 25.0 and 80.0 <= lon <= 95.0:
                        active.append(feat)
    except Exception as exc:
        print(f"[WARN] GDACS Cyclone fetch failed: {exc}")
    return active


def already_sent(sb: Client, event_key: str, phone: str) -> bool:
    res = (
        sb.table("sent_alerts_log")
        .select("id")
        .eq("event_key", event_key)
        .eq("phone", phone)
        .limit(1)
        .execute()
    )
    return bool(res.data)


def log_sent(sb: Client, event_key: str, phone: str, event_type: str) -> None:
    sb.table("sent_alerts_log").insert(
        {"event_key": event_key, "phone": phone, "event_type": event_type}
    ).execute()


def send_sms(phone: str, message: str) -> bool:
    if not SMS_GATEWAY_USER or not SMS_GATEWAY_PASSWORD:
        print(f"[DRY-RUN] Would send SMS to {phone}: {message}")
        return False

    payload = {"message": message, "phoneNumbers": [phone]}
    try:
        resp = requests.post(
            SMS_GATEWAY_URL,
            json=payload,
            auth=(SMS_GATEWAY_USER, SMS_GATEWAY_PASSWORD),
            timeout=15,
        )
        if 200 <= resp.status_code < 300:
            print(f"[OK] SMS sent to {phone}")
            return True
        print(f"[ERR] SMSGate HTTP {resp.status_code}: {resp.text}")
    except Exception as exc:
        print(f"[ERR] SMSGate exception for {phone}: {exc}")
    return False


def dispatch_if_new(
    sb: Client, event_key: str, phone: str, event_type: str, message: str
) -> bool:
    if already_sent(sb, event_key, phone):
        return False
    if send_sms(phone, message):
        log_sent(sb, event_key, phone, event_type)
        time.sleep(10)
        return True
    return False


def run_engine(mode: str, test_phone: Optional[str]) -> None:
    if mode == "test":
        if not test_phone:
            print("[ERR] --phone is required in test mode")
            sys.exit(1)
        msg = "আবহাওয়া (ABHAWA): এটি একটি টেস্ট এসএমএস এলার্ট। আপনার সিস্টেম সঠিকভাবে কাজ করছে।"
        send_sms(test_phone, msg)
        return

    if not SUPABASE_URL or not SUPABASE_SERVICE_KEY:
        print("[ERR] SUPABASE_URL and SUPABASE_SERVICE_KEY must be set.")
        sys.exit(1)

    sb = create_client(SUPABASE_URL, SUPABASE_SERVICE_KEY)
    subs_res = (
        sb.table("subscribers").select("*").eq("is_active", True).execute()
    )
    subscribers = subs_res.data or []
    print(f"[INFO] Loaded {len(subscribers)} active subscribers. Mode={mode}")

    today_str = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")

    earthquakes = fetch_recent_earthquakes()
    cyclones = fetch_gdacs_cyclones()

    for sub in subscribers:
        phone = sub["phone"]
        lat = float(sub["latitude"])
        lon = float(sub["longitude"])
        area = f"{sub.get('upazila', '')}, {sub.get('district', '')}".strip(", ")

        # Emergency checks (Earthquakes & Cyclones) run in both modes
        if sub.get("alert_quake") and earthquakes:
            for q in earthquakes:
                coords = q["geometry"]["coordinates"]
                q_lon, q_lat = float(coords[0]), float(coords[1])
                dist = haversine_km(lat, lon, q_lat, q_lon)
                if dist <= 450.0:
                    mag = q["properties"].get("mag", 0)
                    qid = q.get("id", today_str)
                    msg = (
                        f"জরুরি ভূমিকম্প সতর্কতা! আপনার অবস্থান ({area}) থেকে "
                        f"প্রায় {round(dist)} কি.মি. দূরে {mag} মাত্রার ভূমিকম্প হয়েছে। নিরাপদ স্থানে থাকুন।"
                    )
                    dispatch_if_new(sb, f"quake_{qid}", phone, "earthquake", msg)
                    break

        if sub.get("alert_cyclone") and cyclones:
            c_name = cyclones[0].get("properties", {}).get("name", "ঘূর্ণিঝড়")
            cid = cyclones[0].get("properties", {}).get("eventid", "tc")
            msg = (
                f"ঘূর্ণিঝড় সতর্কতা ({area}): বঙ্গোপসাগরে '{c_name}' সক্রিয় রয়েছে। "
                "আবহাওয়া অধিদপ্তরের নির্দেশনা অনুসরণ করুন ও নিরাপদ আশ্রয়ে থাকুন।"
            )
            dispatch_if_new(
                sb, f"cyclone_{cid}_{today_str}", phone, "cyclone", msg
            )

        if mode == "emergency":
            # Also check coastal pressure drop for cyclone/depression
            if sub.get("alert_cyclone"):
                w = get_open_meteo(lat, lon)
                if w:
                    pressure = w.get("current", {}).get("pressure_msl", 1013)
                    if pressure is not None and pressure < 1002.0:
                        msg = (
                            f"নিম্নচাপ সতর্কতা ({area}): বায়ুচাপ {pressure} hPa-এ নেমেছে। "
                            "ঝড়ো হাওয়া ও বৃষ্টির জন্য প্রস্তুত থাকুন।"
                        )
                        dispatch_if_new(
                            sb, f"pressure_{today_str}", phone, "pressure", msg
                        )
            continue

        # Daily mode: Weather, Rain, Thunderstorm
        w = get_open_meteo(lat, lon)
        if not w:
            continue

        daily = w.get("daily", {})
        t_max = daily.get("temperature_2m_max", [0, 0])
        t_min = daily.get("temperature_2m_min", [0, 0])
        rain_prob = daily.get("precipitation_probability_max", [0, 0])
        w_codes = daily.get("weather_code", [0, 0])

        if sub.get("alert_temp") and len(t_min) >= 2 and len(t_max) >= 2:
            if (t_min[0] - t_min[1]) >= 3.0:
                msg = f"আবহাওয়া বার্তা ({area}): আগামীকাল তাপমাত্রা হঠাৎ ৩°C বা তার বেশি কমতে পারে।"
                dispatch_if_new(sb, f"temp_drop_{today_str}", phone, "temp", msg)
            elif t_max[1] >= 36.0:
                msg = f"তাপপ্রবাহ সতর্কতা ({area}): আগামীকাল সর্বোচ্চ তাপমাত্রা {round(t_max[1])}°C হতে পারে। প্রচুর পানি পান করুন।"
                dispatch_if_new(sb, f"heatwave_{today_str}", phone, "temp", msg)
            elif t_min[1] <= 10.0:
                msg = f"শৈত্যপ্রবাহ সতর্কতা ({area}): আগামীকাল সর্বনিম্ন তাপমাত্রা {round(t_min[1])}°C হতে পারে। গরম কাপড় ব্যবহার করুন।"
                dispatch_if_new(sb, f"coldwave_{today_str}", phone, "temp", msg)

        if sub.get("alert_temp") and any(c in (45, 48) for c in w_codes):
            msg = f"🌫️ ঘন কুয়াশা সতর্কতা ({area}): ঘন কুয়াশা ও কম দৃশ্যমানতার সম্ভাবনা রয়েছে। সড়কে চলাচলে সতর্ক থাকুন।"
            dispatch_if_new(sb, f"fog_{today_str}", phone, "fog", msg)

        if sub.get("alert_rain") and len(rain_prob) >= 2 and rain_prob[1] >= 60:
            msg = f"বৃষ্টির সতর্কতা ({area}): আগামীকাল বৃষ্টির সম্ভাবনা {rain_prob[1]}%। বাইরে বের হলে ছাতা সাথে রাখুন।"
            dispatch_if_new(sb, f"rain_{today_str}", phone, "rain", msg)

        if sub.get("alert_thunder") and any(c in (95, 96, 99) for c in w_codes):
            msg = f"বজ্রপাত সতর্কতা ({area}): বজ্রসহ বৃষ্টির সম্ভাবনা রয়েছে। খোলা জায়গা ও গাছের নিচে অবস্থান করবেন না।"
            dispatch_if_new(sb, f"thunder_{today_str}", phone, "thunder", msg)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="ABHAWA SMS Alert Engine")
    parser.add_argument(
        "--mode",
        choices=["daily", "emergency", "test"],
        default="daily",
        help="Execution mode",
    )
    parser.add_argument("--phone", default=None, help="Phone number for test mode")
    args = parser.parse_args()
    run_engine(args.mode, args.phone)
