-- ABHAWA (আবহাওয়া) Supabase PostgreSQL Schema & Strict RLS

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. Subscribers Table
CREATE TABLE IF NOT EXISTS public.subscribers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT,
    phone TEXT UNIQUE NOT NULL,
    district TEXT NOT NULL,
    upazila TEXT NOT NULL,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    alert_temp BOOLEAN NOT NULL DEFAULT true,
    alert_rain BOOLEAN NOT NULL DEFAULT true,
    alert_thunder BOOLEAN NOT NULL DEFAULT true,
    alert_quake BOOLEAN NOT NULL DEFAULT true,
    alert_cyclone BOOLEAN NOT NULL DEFAULT true,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. Sent Alerts Deduplication Log
CREATE TABLE IF NOT EXISTS public.sent_alerts_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_key TEXT NOT NULL,
    phone TEXT NOT NULL,
    event_type TEXT NOT NULL,
    sent_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(event_key, phone)
);

-- 3. Enable Strict Row Level Security (RLS)
ALTER TABLE public.subscribers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sent_alerts_log ENABLE ROW LEVEL SECURITY;

-- Deny direct SELECT/INSERT/UPDATE/DELETE for anon role so phone numbers cannot be scraped
REVOKE ALL ON public.subscribers FROM anon;
REVOKE ALL ON public.sent_alerts_log FROM anon;

-- 4. SECURITY DEFINER RPC: Upsert Subscriber
CREATE OR REPLACE FUNCTION public.upsert_subscriber(
    p_name TEXT,
    p_phone TEXT,
    p_district TEXT,
    p_upazila TEXT,
    p_latitude DOUBLE PRECISION,
    p_longitude DOUBLE PRECISION,
    p_alert_temp BOOLEAN DEFAULT true,
    p_alert_rain BOOLEAN DEFAULT true,
    p_alert_thunder BOOLEAN DEFAULT true,
    p_alert_quake BOOLEAN DEFAULT true,
    p_alert_cyclone BOOLEAN DEFAULT true
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.subscribers (
        name, phone, district, upazila, latitude, longitude,
        alert_temp, alert_rain, alert_thunder, alert_quake, alert_cyclone,
        is_active, updated_at
    )
    VALUES (
        p_name, p_phone, p_district, p_upazila, p_latitude, p_longitude,
        p_alert_temp, p_alert_rain, p_alert_thunder, p_alert_quake, p_alert_cyclone,
        true, now()
    )
    ON CONFLICT (phone) DO UPDATE SET
        name = COALESCE(EXCLUDED.name, public.subscribers.name),
        district = EXCLUDED.district,
        upazila = EXCLUDED.upazila,
        latitude = EXCLUDED.latitude,
        longitude = EXCLUDED.longitude,
        alert_temp = EXCLUDED.alert_temp,
        alert_rain = EXCLUDED.alert_rain,
        alert_thunder = EXCLUDED.alert_thunder,
        alert_quake = EXCLUDED.alert_quake,
        alert_cyclone = EXCLUDED.alert_cyclone,
        is_active = true,
        updated_at = now();
END;
$$;

-- 5. SECURITY DEFINER RPC: Unsubscribe by Phone
CREATE OR REPLACE FUNCTION public.unsubscribe_by_phone(p_phone TEXT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE public.subscribers
    SET is_active = false, updated_at = now()
    WHERE phone = p_phone;
END;
$$;

GRANT EXECUTE ON FUNCTION public.upsert_subscriber(
    TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION,
    BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN
) TO anon;

GRANT EXECUTE ON FUNCTION public.unsubscribe_by_phone(TEXT) TO anon;

-- 6. Community Weather Observations Table ("এলাকার লাইভ অবস্থা")
CREATE TABLE IF NOT EXISTS public.observations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    upazila TEXT NOT NULL,
    district TEXT NOT NULL,
    condition_key TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.observations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow public read of recent observations"
ON public.observations
FOR SELECT
TO anon
USING (created_at >= now() - interval '3 hours');

CREATE POLICY "Allow anonymous insert of observations"
ON public.observations
FOR INSERT
TO anon
WITH CHECK (true);
