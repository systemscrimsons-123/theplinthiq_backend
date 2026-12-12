-- =============================================================================
-- THE PLINTH IQ / Curato Matrix — Server Database Initialization SQL
-- Generated from local database "plinth_db" (PostgreSQL 18 / Prisma schema)
-- Compatible with PostgreSQL 14, 15, 16, 17, and 18.
--
-- Includes:
--   * All 19 custom enums
--   * All 53 tables (52 application tables + _prisma_migrations)
--   * All sequences, primary keys, unique constraints, indexes, and foreign keys
--   * All 8 PL/pgSQL functions and 7 triggers
--   * Required reference data: taxonomy_terms (59), interaction_permissions (16),
--     and _prisma_migrations (21)
--
-- Usage (after creating the target database):
--   psql -U postgres -d plinth_db -v ON_ERROR_STOP=1 -f scripts/init-server-db.sql
-- Or run scripts/setup-server-db.sh to create the database and apply this file.
-- =============================================================================

--
-- PostgreSQL database dump
--


-- Dumped from database version 18.7
-- Dumped by pg_dump version 18.7

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: account_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.account_status AS ENUM (
    'active',
    'inactive',
    'pending_verification'
);


--
-- Name: brief_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.brief_status AS ENUM (
    'draft',
    'published',
    'closed'
);


--
-- Name: brief_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.brief_type AS ENUM (
    'gallery_open_call',
    'curatorial_brief',
    'patronage_brief'
);


--
-- Name: career_stage; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.career_stage AS ENUM (
    'emerging',
    'mid_career',
    'established'
);


--
-- Name: collecting_intent; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.collecting_intent AS ENUM (
    'supporting_emerging',
    'institutional_acquisition',
    'meeting_artists_directly',
    'discovering_unrepresented_talent'
);


--
-- Name: cv_entry_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.cv_entry_type AS ENUM (
    'exhibition',
    'award',
    'residency',
    'education',
    'publication',
    'collection',
    'additional'
);


--
-- Name: open_call_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.open_call_status AS ENUM (
    'accepting_pitches',
    'reviewing_portfolios_closed',
    'invite_only'
);


--
-- Name: pitch_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.pitch_status AS ENUM (
    'submitted',
    'under_review',
    'saved',
    'accepted',
    'declined',
    'shortlisted'
);


--
-- Name: platform_intent; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.platform_intent AS ENUM (
    'open_to_gallery_representation',
    'seeking_group_shows',
    'seeking_residencies',
    'open_to_collector_visits',
    'other'
);


--
-- Name: professional_sub_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.professional_sub_type AS ENUM (
    'curator',
    'art_advisor'
);


--
-- Name: representation_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.representation_status AS ENUM (
    'unrepresented_seeking',
    'represented_non_exclusive',
    'fully_represented'
);


--
-- Name: request_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.request_status AS ENUM (
    'pending',
    'accepted',
    'declined'
);


--
-- Name: request_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.request_type AS ENUM (
    'pvr',
    'introduction',
    'visit',
    'enquiry'
);


--
-- Name: scale_range; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.scale_range AS ENUM (
    'small',
    'medium',
    'large'
);


--
-- Name: space_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.space_type AS ENUM (
    'digital',
    'commercial_brick_mortar',
    'hybrid_pop_up',
    'non_profit_project_space',
    'artist_run_space'
);


--
-- Name: taxonomy_category; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.taxonomy_category AS ENUM (
    'medium',
    'aesthetic',
    'interest'
);


--
-- Name: user_role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.user_role AS ENUM (
    'artist',
    'gallery',
    'art_professional',
    'collector',
    'admin'
);


--
-- Name: verification_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.verification_status AS ENUM (
    'unverified',
    'pending',
    'verified',
    'rejected'
);


--
-- Name: visit_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.visit_status AS ENUM (
    'pending',
    'accepted',
    'declined',
    'scheduled',
    'completed',
    'cancelled'
);


--
-- Name: consume_pitch_allowance(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.consume_pitch_allowance(p_artist_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  period_start_val DATE := DATE_TRUNC('month', CURRENT_DATE)::DATE;
  period_end_val   DATE := (DATE_TRUNC('month', CURRENT_DATE) + INTERVAL '1 month' - INTERVAL '1 day')::DATE;
  used INT; lim INT;
BEGIN
  INSERT INTO artist_pitch_allowances (artist_id, period_start, period_end, pitch_limit, pitches_used)
  VALUES (p_artist_id, period_start_val, period_end_val, 3, 0)
  ON CONFLICT (artist_id, period_start) DO NOTHING;

  SELECT pitches_used, pitch_limit INTO used, lim
    FROM artist_pitch_allowances
   WHERE artist_id = p_artist_id AND period_start = period_start_val
     FOR UPDATE;

  IF used >= lim THEN
    RAISE EXCEPTION 'Monthly pitch limit of % reached for artist %', lim, p_artist_id;
  END IF;

  UPDATE artist_pitch_allowances SET pitches_used = pitches_used + 1
   WHERE artist_id = p_artist_id AND period_start = period_start_val;
END;
$$;


--
-- Name: enforce_artist_aesthetic_limit(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_artist_aesthetic_limit() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF (SELECT COUNT(*) FROM artist_aesthetics WHERE artist_id = NEW.artist_id) >= 10 THEN
    RAISE EXCEPTION 'Artist may have at most 10 aesthetics (artist_id=%)', NEW.artist_id;
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: enforce_brief_poster_role(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_brief_poster_role() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE poster_role user_role;
BEGIN
  SELECT role INTO poster_role FROM users WHERE id = NEW.posted_by_user_id;
  IF NEW.brief_type = 'gallery_open_call' AND poster_role <> 'gallery' THEN
    RAISE EXCEPTION 'gallery_open_call briefs must be posted by a gallery user';
  END IF;
  IF NEW.brief_type = 'curatorial_brief' AND poster_role <> 'art_professional' THEN
    RAISE EXCEPTION 'curatorial_brief briefs must be posted by an art_professional user';
  END IF;
  IF NEW.brief_type = 'patronage_brief' AND poster_role <> 'collector' THEN
    RAISE EXCEPTION 'patronage_brief briefs must be posted by a collector user';
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: enforce_follow_role_pairs(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_follow_role_pairs() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  -- Disabled strict role checking. Logic is now handled securely in social.service.ts
  RETURN NEW;
END;
$$;


--
-- Name: enforce_portfolio_public_limit(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_portfolio_public_limit() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.is_public = TRUE THEN
    IF (SELECT COUNT(*) FROM portfolio_items WHERE artist_id = NEW.artist_id AND is_public = TRUE AND id IS DISTINCT FROM NEW.id) >= 10 THEN
      RAISE EXCEPTION 'Artist may have at most 10 public portfolio items (artist_id=%)', NEW.artist_id;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: enforce_pvr_grant_request_type(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_pvr_grant_request_type() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE req_type request_type; req_status request_status;
BEGIN
  SELECT request_type, status INTO req_type, req_status FROM requests WHERE id = NEW.request_id;
  IF req_type <> 'pvr' THEN
    RAISE EXCEPTION 'pvr_access_grants must reference a pvr request (got %)', req_type;
  END IF;
  IF req_status <> 'accepted' THEN
    RAISE EXCEPTION 'pvr_access_grants must reference an accepted request (got %)', req_status;
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: enforce_shortlist_owner_role(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_shortlist_owner_role() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE owner_role user_role;
BEGIN
  SELECT role INTO owner_role FROM users WHERE id = NEW.owner_id;
  IF owner_role <> 'art_professional' THEN
    RAISE EXCEPTION 'Only art_professional users may create shortlists';
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: enforce_visit_request_type(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_visit_request_type() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE req_type request_type;
BEGIN
  SELECT request_type INTO req_type FROM requests WHERE id = NEW.request_id;
  IF req_type <> 'visit' THEN
    RAISE EXCEPTION 'visit_requests must reference a visit request (got %)', req_type;
  END IF;
  RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: _prisma_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public._prisma_migrations (
    id character varying(36) NOT NULL,
    checksum character varying(64) NOT NULL,
    finished_at timestamp with time zone,
    migration_name character varying(255) NOT NULL,
    logs text,
    rolled_back_at timestamp with time zone,
    started_at timestamp with time zone DEFAULT now() NOT NULL,
    applied_steps_count integer DEFAULT 0 NOT NULL
);


--
-- Name: admin_actions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.admin_actions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    admin_id uuid NOT NULL,
    action_type character varying(50) NOT NULL,
    target_user_id uuid,
    notes text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: art_professional_interests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.art_professional_interests (
    professional_id uuid NOT NULL,
    interest_id uuid NOT NULL
);


--
-- Name: art_professional_preference_mediums; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.art_professional_preference_mediums (
    user_id uuid NOT NULL,
    medium_id uuid NOT NULL
);


--
-- Name: art_professional_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.art_professional_preferences (
    user_id uuid NOT NULL,
    preferred_career_stages public.career_stage[],
    preferred_scale public.scale_range[],
    preferred_location character varying(150),
    note text
);


--
-- Name: art_professional_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.art_professional_profiles (
    user_id uuid NOT NULL,
    sub_type public.professional_sub_type NOT NULL,
    display_name character varying(150) NOT NULL,
    photo_url text,
    organisation character varying(200),
    biography text,
    background_text text,
    city character varying(100),
    country character varying(100),
    website_url text,
    social_links jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    working_name character varying(150),
    job_title character varying(150),
    years_experience character varying(50),
    state_region character varying(100),
    why_joined text,
    what_drives text,
    current_focus text,
    additional_interests text
);


--
-- Name: artist_aesthetics; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_aesthetics (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    artist_id uuid NOT NULL,
    aesthetic_id uuid,
    custom_label character varying(100),
    CONSTRAINT chk_aesthetic_xor CHECK ((((aesthetic_id IS NOT NULL) AND (custom_label IS NULL)) OR ((aesthetic_id IS NULL) AND (custom_label IS NOT NULL))))
);


--
-- Name: artist_cv_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_cv_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    artist_id uuid NOT NULL,
    entry_type public.cv_entry_type NOT NULL,
    title character varying(200) NOT NULL,
    organisation character varying(200),
    year integer,
    description text
);


--
-- Name: artist_material_tags; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_material_tags (
    artist_id uuid NOT NULL,
    tag character varying(60) NOT NULL
);


--
-- Name: artist_mediums; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_mediums (
    artist_id uuid NOT NULL,
    medium_id uuid NOT NULL
);


--
-- Name: artist_pitch_allowances; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_pitch_allowances (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    artist_id uuid NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    pitch_limit integer DEFAULT 3 NOT NULL,
    pitches_used integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: artist_platform_intent; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_platform_intent (
    artist_id uuid NOT NULL,
    intent public.platform_intent NOT NULL,
    other_text character varying(150)
);


--
-- Name: artist_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_profiles (
    user_id uuid NOT NULL,
    working_name character varying(150) NOT NULL,
    photo_url text,
    city character varying(100),
    state_region character varying(100),
    country character varying(100),
    career_stage public.career_stage,
    website_url text,
    social_links jsonb DEFAULT '{}'::jsonb NOT NULL,
    artist_statement text,
    biography text,
    representation_status public.representation_status,
    availability_status character varying(200),
    cv_document_url text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    full_name character varying(150),
    current_focus character varying(500),
    preferred_locations text[] DEFAULT ARRAY[]::text[],
    additional_notes character varying(500),
    pitch_package jsonb DEFAULT '{}'::jsonb,
    banner_url text
);


--
-- Name: artist_scale_ranges; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.artist_scale_ranges (
    artist_id uuid NOT NULL,
    scale public.scale_range NOT NULL
);


--
-- Name: brief_images; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brief_images (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    brief_id uuid NOT NULL,
    image_url text NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL
);


--
-- Name: brief_mediums; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brief_mediums (
    brief_id uuid NOT NULL,
    medium_id uuid NOT NULL
);


--
-- Name: briefs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.briefs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    posted_by_user_id uuid NOT NULL,
    brief_type public.brief_type NOT NULL,
    title character varying(200) NOT NULL,
    description text NOT NULL,
    opportunity_type character varying(100),
    exhibition_theme character varying(200),
    required_career_stages public.career_stage[],
    scale_requirements public.scale_range[],
    location character varying(150),
    submission_deadline date,
    event_start_date date,
    event_end_date date,
    artist_requirements text,
    additional_info text,
    status public.brief_status DEFAULT 'draft'::public.brief_status NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL
);


--
-- Name: collection_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collection_items (
    collection_id uuid NOT NULL,
    portfolio_item_id uuid NOT NULL,
    note character varying(300),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: collections; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    collector_id uuid NOT NULL,
    name character varying(150) NOT NULL,
    description text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    collection_type character varying(30) DEFAULT 'moodboard'::character varying NOT NULL,
    CONSTRAINT collections_type_check CHECK (((collection_type)::text = ANY ((ARRAY['collection'::character varying, 'moodboard'::character varying, 'private_viewing'::character varying])::text[])))
);


--
-- Name: collector_career_stage_prefs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collector_career_stage_prefs (
    collector_id uuid NOT NULL,
    career_stage public.career_stage NOT NULL
);


--
-- Name: collector_intents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collector_intents (
    collector_id uuid NOT NULL,
    intent public.collecting_intent NOT NULL
);


--
-- Name: collector_interests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collector_interests (
    collector_id uuid NOT NULL,
    interest_id uuid NOT NULL
);


--
-- Name: collector_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collector_profiles (
    user_id uuid NOT NULL,
    display_handle character varying(100) NOT NULL,
    real_name character varying(150),
    is_pseudonymous boolean DEFAULT true NOT NULL,
    city character varying(100),
    country character varying(100),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    photo_url text,
    bio text,
    state_region character varying(100),
    website_url character varying(255),
    privacy_tier character varying(50) DEFAULT 'public'::character varying,
    allow_direct_inquiries boolean DEFAULT true NOT NULL,
    privacy_settings jsonb DEFAULT '{}'::jsonb NOT NULL,
    banner_url text,
    collecting_eras jsonb DEFAULT '[]'::jsonb NOT NULL,
    collecting_since character varying(10),
    collector_type character varying(100),
    curatorial_statement text,
    instagram_handle character varying(100),
    linkedin_handle character varying(100),
    spatial_contexts jsonb DEFAULT '[]'::jsonb NOT NULL
);


--
-- Name: contact_reveals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contact_reveals (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    revealer_id uuid NOT NULL,
    target_id uuid NOT NULL,
    revealed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: engagement_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.engagement_events (
    id bigint NOT NULL,
    user_id uuid,
    event_type character varying(50) NOT NULL,
    entity_type character varying(50),
    entity_id uuid,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: engagement_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.engagement_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: engagement_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.engagement_events_id_seq OWNED BY public.engagement_events.id;


--
-- Name: follows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.follows (
    follower_id uuid NOT NULL,
    followee_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: gallery_exhibitions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.gallery_exhibitions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    gallery_id uuid NOT NULL,
    title character varying(200) NOT NULL,
    description text,
    start_date date,
    end_date date,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    image_url text,
    exhibition_type character varying(100),
    participating_artists text[] DEFAULT ARRAY[]::text[]
);


--
-- Name: gallery_locations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.gallery_locations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    gallery_id uuid NOT NULL,
    street_address character varying(200),
    city character varying(100),
    country character varying(100),
    postcode character varying(20),
    is_primary boolean DEFAULT false NOT NULL,
    state_region character varying(100)
);


--
-- Name: gallery_mediums; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.gallery_mediums (
    gallery_id uuid NOT NULL,
    medium_id uuid NOT NULL
);


--
-- Name: gallery_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.gallery_profiles (
    user_id uuid NOT NULL,
    gallery_name character varying(200) NOT NULL,
    logo_url text,
    space_type public.space_type,
    director_name character varying(150),
    director_email character varying(255),
    director_email_verified boolean DEFAULT false NOT NULL,
    ethos_statement text,
    open_call_status public.open_call_status DEFAULT 'invite_only'::public.open_call_status NOT NULL,
    visit_policy_enabled boolean DEFAULT false NOT NULL,
    direct_outreach_enabled boolean DEFAULT false NOT NULL,
    website_url text,
    social_links jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    also_known_as character varying(200),
    cover_image_url text,
    year_established integer,
    number_of_locations character varying(50),
    mission text,
    represented_artists_count integer,
    initial_artists text[] DEFAULT ARRAY[]::text[]
);


--
-- Name: gallery_roster; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.gallery_roster (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    gallery_id uuid NOT NULL,
    artist_id uuid NOT NULL,
    note character varying(200),
    added_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    representation_type character varying(50) DEFAULT 'exclusive'::character varying,
    status character varying(30) DEFAULT 'active'::character varying NOT NULL
);


--
-- Name: gallery_target_career_stages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.gallery_target_career_stages (
    gallery_id uuid NOT NULL,
    career_stage public.career_stage NOT NULL
);


--
-- Name: interaction_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.interaction_permissions (
    from_role public.user_role NOT NULL,
    to_role public.user_role NOT NULL,
    mode character varying(20) NOT NULL
);


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    actor_id uuid,
    category character varying(30) NOT NULL,
    type character varying(50) NOT NULL,
    title character varying(180) NOT NULL,
    message text NOT NULL,
    link character varying(500),
    metadata jsonb DEFAULT '{}'::jsonb,
    read_at timestamp with time zone,
    deleted_at timestamp with time zone,
    email_sent_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: pitch_portfolio_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pitch_portfolio_items (
    pitch_id uuid NOT NULL,
    portfolio_item_id uuid NOT NULL
);


--
-- Name: pitch_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pitch_status_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    pitch_id uuid NOT NULL,
    from_status public.pitch_status,
    to_status public.pitch_status NOT NULL,
    changed_by uuid,
    changed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    note text
);


--
-- Name: pitches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pitches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    brief_id uuid NOT NULL,
    artist_id uuid NOT NULL,
    statement text NOT NULL,
    status public.pitch_status DEFAULT 'submitted'::public.pitch_status NOT NULL,
    decline_reason character varying(100),
    decline_feedback text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    curator_notes text
);


--
-- Name: portfolio_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.portfolio_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    artist_id uuid NOT NULL,
    image_url text NOT NULL,
    title character varying(200),
    year integer,
    medium character varying(150),
    dimensions character varying(100),
    context_notes text,
    is_public boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: pvr_access_grant_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pvr_access_grant_items (
    request_id uuid NOT NULL,
    portfolio_item_id uuid NOT NULL
);


--
-- Name: pvr_access_grants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pvr_access_grants (
    request_id uuid NOT NULL,
    granted_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at timestamp with time zone,
    revoked_at timestamp with time zone,
    notes text,
    shared_documents jsonb DEFAULT '[]'::jsonb,
    completed_at timestamp with time zone
);


--
-- Name: request_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.request_status_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    request_id uuid NOT NULL,
    from_status public.request_status,
    to_status public.request_status NOT NULL,
    changed_by uuid,
    changed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    note text
);


--
-- Name: requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    requester_id uuid NOT NULL,
    recipient_id uuid NOT NULL,
    request_type public.request_type NOT NULL,
    status public.request_status DEFAULT 'pending'::public.request_status NOT NULL,
    message text,
    decline_reason character varying(100),
    decline_feedback text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    responded_at timestamp with time zone
);


--
-- Name: shortlist_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.shortlist_items (
    shortlist_id uuid NOT NULL,
    artist_id uuid NOT NULL,
    added_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: shortlists; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.shortlists (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    owner_id uuid NOT NULL,
    name character varying(150) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    description text
);


--
-- Name: taxonomy_terms; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.taxonomy_terms (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    category public.taxonomy_category NOT NULL,
    label character varying(100) NOT NULL
);


--
-- Name: thread_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.thread_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    thread_id uuid NOT NULL,
    sender_id uuid NOT NULL,
    body text NOT NULL,
    sent_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: thread_participants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.thread_participants (
    thread_id uuid NOT NULL,
    user_id uuid NOT NULL
);


--
-- Name: threads; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.threads (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    originating_request_id uuid,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: uploaded_assets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.uploaded_assets (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    key text NOT NULL,
    url text NOT NULL,
    filename text NOT NULL,
    mime_type text NOT NULL,
    size integer,
    folder text DEFAULT 'media'::text NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email1 character varying(255) NOT NULL,
    email2 character varying(255),
    phone1 character varying(30),
    phone2 character varying(30),
    password_hash character varying(255) NOT NULL,
    role public.user_role NOT NULL,
    status public.account_status DEFAULT 'pending_verification'::public.account_status NOT NULL,
    verification_status public.verification_status DEFAULT 'unverified'::public.verification_status NOT NULL,
    email_verified_at timestamp with time zone,
    onboarding_completed boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    settings jsonb DEFAULT '{}'::jsonb
);


--
-- Name: verification_submissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.verification_submissions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    evidence_url text,
    evidence_notes text,
    submitted_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    decision public.verification_status,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    reviewer_notes text,
    evidence_details jsonb DEFAULT '{}'::jsonb
);


--
-- Name: visit_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.visit_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    request_id uuid NOT NULL,
    requested_date date,
    requested_time time without time zone,
    location character varying(250),
    purpose text,
    status public.visit_status DEFAULT 'pending'::public.visit_status NOT NULL,
    confirmed_date date,
    confirmed_time time without time zone,
    notes text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp with time zone NOT NULL
);


--
-- Name: visit_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.visit_status_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    visit_id uuid NOT NULL,
    from_status public.visit_status,
    to_status public.visit_status NOT NULL,
    changed_by uuid,
    changed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    note text
);


--
-- Name: engagement_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.engagement_events ALTER COLUMN id SET DEFAULT nextval('public.engagement_events_id_seq'::regclass);


--
-- Name: _prisma_migrations _prisma_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public._prisma_migrations
    ADD CONSTRAINT _prisma_migrations_pkey PRIMARY KEY (id);


--
-- Name: admin_actions admin_actions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_actions
    ADD CONSTRAINT admin_actions_pkey PRIMARY KEY (id);


--
-- Name: art_professional_interests art_professional_interests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_interests
    ADD CONSTRAINT art_professional_interests_pkey PRIMARY KEY (professional_id, interest_id);


--
-- Name: art_professional_preference_mediums art_professional_preference_mediums_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_preference_mediums
    ADD CONSTRAINT art_professional_preference_mediums_pkey PRIMARY KEY (user_id, medium_id);


--
-- Name: art_professional_preferences art_professional_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_preferences
    ADD CONSTRAINT art_professional_preferences_pkey PRIMARY KEY (user_id);


--
-- Name: art_professional_profiles art_professional_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_profiles
    ADD CONSTRAINT art_professional_profiles_pkey PRIMARY KEY (user_id);


--
-- Name: artist_aesthetics artist_aesthetics_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_aesthetics
    ADD CONSTRAINT artist_aesthetics_pkey PRIMARY KEY (id);


--
-- Name: artist_cv_entries artist_cv_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_cv_entries
    ADD CONSTRAINT artist_cv_entries_pkey PRIMARY KEY (id);


--
-- Name: artist_material_tags artist_material_tags_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_material_tags
    ADD CONSTRAINT artist_material_tags_pkey PRIMARY KEY (artist_id, tag);


--
-- Name: artist_mediums artist_mediums_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_mediums
    ADD CONSTRAINT artist_mediums_pkey PRIMARY KEY (artist_id, medium_id);


--
-- Name: artist_pitch_allowances artist_pitch_allowances_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_pitch_allowances
    ADD CONSTRAINT artist_pitch_allowances_pkey PRIMARY KEY (id);


--
-- Name: artist_platform_intent artist_platform_intent_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_platform_intent
    ADD CONSTRAINT artist_platform_intent_pkey PRIMARY KEY (artist_id, intent);


--
-- Name: artist_profiles artist_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_profiles
    ADD CONSTRAINT artist_profiles_pkey PRIMARY KEY (user_id);


--
-- Name: artist_scale_ranges artist_scale_ranges_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_scale_ranges
    ADD CONSTRAINT artist_scale_ranges_pkey PRIMARY KEY (artist_id, scale);


--
-- Name: brief_images brief_images_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_images
    ADD CONSTRAINT brief_images_pkey PRIMARY KEY (id);


--
-- Name: brief_mediums brief_mediums_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_mediums
    ADD CONSTRAINT brief_mediums_pkey PRIMARY KEY (brief_id, medium_id);


--
-- Name: briefs briefs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.briefs
    ADD CONSTRAINT briefs_pkey PRIMARY KEY (id);


--
-- Name: collection_items collection_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_items
    ADD CONSTRAINT collection_items_pkey PRIMARY KEY (collection_id, portfolio_item_id);


--
-- Name: collections collections_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_pkey PRIMARY KEY (id);


--
-- Name: collector_career_stage_prefs collector_career_stage_prefs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_career_stage_prefs
    ADD CONSTRAINT collector_career_stage_prefs_pkey PRIMARY KEY (collector_id, career_stage);


--
-- Name: collector_intents collector_intents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_intents
    ADD CONSTRAINT collector_intents_pkey PRIMARY KEY (collector_id, intent);


--
-- Name: collector_interests collector_interests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_interests
    ADD CONSTRAINT collector_interests_pkey PRIMARY KEY (collector_id, interest_id);


--
-- Name: collector_profiles collector_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_profiles
    ADD CONSTRAINT collector_profiles_pkey PRIMARY KEY (user_id);


--
-- Name: contact_reveals contact_reveals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_reveals
    ADD CONSTRAINT contact_reveals_pkey PRIMARY KEY (id);


--
-- Name: engagement_events engagement_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.engagement_events
    ADD CONSTRAINT engagement_events_pkey PRIMARY KEY (id);


--
-- Name: follows follows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.follows
    ADD CONSTRAINT follows_pkey PRIMARY KEY (follower_id, followee_id);


--
-- Name: gallery_exhibitions gallery_exhibitions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_exhibitions
    ADD CONSTRAINT gallery_exhibitions_pkey PRIMARY KEY (id);


--
-- Name: gallery_locations gallery_locations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_locations
    ADD CONSTRAINT gallery_locations_pkey PRIMARY KEY (id);


--
-- Name: gallery_mediums gallery_mediums_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_mediums
    ADD CONSTRAINT gallery_mediums_pkey PRIMARY KEY (gallery_id, medium_id);


--
-- Name: gallery_profiles gallery_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_profiles
    ADD CONSTRAINT gallery_profiles_pkey PRIMARY KEY (user_id);


--
-- Name: gallery_roster gallery_roster_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_roster
    ADD CONSTRAINT gallery_roster_pkey PRIMARY KEY (id);


--
-- Name: gallery_target_career_stages gallery_target_career_stages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_target_career_stages
    ADD CONSTRAINT gallery_target_career_stages_pkey PRIMARY KEY (gallery_id, career_stage);


--
-- Name: interaction_permissions interaction_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.interaction_permissions
    ADD CONSTRAINT interaction_permissions_pkey PRIMARY KEY (from_role, to_role);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: pitch_portfolio_items pitch_portfolio_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitch_portfolio_items
    ADD CONSTRAINT pitch_portfolio_items_pkey PRIMARY KEY (pitch_id, portfolio_item_id);


--
-- Name: pitch_status_history pitch_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitch_status_history
    ADD CONSTRAINT pitch_status_history_pkey PRIMARY KEY (id);


--
-- Name: pitches pitches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitches
    ADD CONSTRAINT pitches_pkey PRIMARY KEY (id);


--
-- Name: portfolio_items portfolio_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.portfolio_items
    ADD CONSTRAINT portfolio_items_pkey PRIMARY KEY (id);


--
-- Name: pvr_access_grant_items pvr_access_grant_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pvr_access_grant_items
    ADD CONSTRAINT pvr_access_grant_items_pkey PRIMARY KEY (request_id, portfolio_item_id);


--
-- Name: pvr_access_grants pvr_access_grants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pvr_access_grants
    ADD CONSTRAINT pvr_access_grants_pkey PRIMARY KEY (request_id);


--
-- Name: request_status_history request_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.request_status_history
    ADD CONSTRAINT request_status_history_pkey PRIMARY KEY (id);


--
-- Name: requests requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_pkey PRIMARY KEY (id);


--
-- Name: shortlist_items shortlist_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shortlist_items
    ADD CONSTRAINT shortlist_items_pkey PRIMARY KEY (shortlist_id, artist_id);


--
-- Name: shortlists shortlists_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shortlists
    ADD CONSTRAINT shortlists_pkey PRIMARY KEY (id);


--
-- Name: taxonomy_terms taxonomy_terms_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.taxonomy_terms
    ADD CONSTRAINT taxonomy_terms_pkey PRIMARY KEY (id);


--
-- Name: thread_messages thread_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_messages
    ADD CONSTRAINT thread_messages_pkey PRIMARY KEY (id);


--
-- Name: thread_participants thread_participants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_participants
    ADD CONSTRAINT thread_participants_pkey PRIMARY KEY (thread_id, user_id);


--
-- Name: threads threads_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.threads
    ADD CONSTRAINT threads_pkey PRIMARY KEY (id);


--
-- Name: uploaded_assets uploaded_assets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.uploaded_assets
    ADD CONSTRAINT uploaded_assets_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: verification_submissions verification_submissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verification_submissions
    ADD CONSTRAINT verification_submissions_pkey PRIMARY KEY (id);


--
-- Name: visit_requests visit_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.visit_requests
    ADD CONSTRAINT visit_requests_pkey PRIMARY KEY (id);


--
-- Name: visit_status_history visit_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.visit_status_history
    ADD CONSTRAINT visit_status_history_pkey PRIMARY KEY (id);


--
-- Name: artist_pitch_allowances_artist_id_period_start_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX artist_pitch_allowances_artist_id_period_start_key ON public.artist_pitch_allowances USING btree (artist_id, period_start);


--
-- Name: contact_reveals_revealer_id_target_id_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX contact_reveals_revealer_id_target_id_key ON public.contact_reveals USING btree (revealer_id, target_id);


--
-- Name: gallery_roster_gallery_id_artist_id_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX gallery_roster_gallery_id_artist_id_key ON public.gallery_roster USING btree (gallery_id, artist_id);


--
-- Name: idx_briefs_type_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_briefs_type_status ON public.briefs USING btree (brief_type, status);


--
-- Name: idx_events_type_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_events_type_created ON public.engagement_events USING btree (event_type, created_at);


--
-- Name: idx_pitches_artist; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_pitches_artist ON public.pitches USING btree (artist_id);


--
-- Name: idx_pitches_brief; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_pitches_brief ON public.pitches USING btree (brief_id);


--
-- Name: idx_portfolio_artist; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_portfolio_artist ON public.portfolio_items USING btree (artist_id);


--
-- Name: idx_requests_recipient; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_requests_recipient ON public.requests USING btree (recipient_id, status);


--
-- Name: idx_requests_requester; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_requests_requester ON public.requests USING btree (requester_id, status);


--
-- Name: idx_uploaded_assets_folder; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_uploaded_assets_folder ON public.uploaded_assets USING btree (folder);


--
-- Name: idx_uploaded_assets_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_uploaded_assets_user ON public.uploaded_assets USING btree (user_id);


--
-- Name: idx_visit_requests_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_visit_requests_status ON public.visit_requests USING btree (status);


--
-- Name: notifications_user_id_deleted_at_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX notifications_user_id_deleted_at_created_at_idx ON public.notifications USING btree (user_id, deleted_at, created_at);


--
-- Name: notifications_user_id_read_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX notifications_user_id_read_at_idx ON public.notifications USING btree (user_id, read_at);


--
-- Name: pitches_brief_id_artist_id_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX pitches_brief_id_artist_id_key ON public.pitches USING btree (brief_id, artist_id);


--
-- Name: taxonomy_terms_category_label_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX taxonomy_terms_category_label_key ON public.taxonomy_terms USING btree (category, label);


--
-- Name: uploaded_assets_key_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uploaded_assets_key_key ON public.uploaded_assets USING btree (key);


--
-- Name: uq_artist_aesthetic_custom; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_artist_aesthetic_custom ON public.artist_aesthetics USING btree (artist_id, lower((custom_label)::text)) WHERE (custom_label IS NOT NULL);


--
-- Name: uq_artist_aesthetic_term; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_artist_aesthetic_term ON public.artist_aesthetics USING btree (artist_id, aesthetic_id) WHERE (aesthetic_id IS NOT NULL);


--
-- Name: users_email1_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX users_email1_key ON public.users USING btree (email1);


--
-- Name: visit_requests_request_id_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX visit_requests_request_id_key ON public.visit_requests USING btree (request_id);


--
-- Name: artist_aesthetics trg_artist_aesthetic_limit; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_artist_aesthetic_limit BEFORE INSERT ON public.artist_aesthetics FOR EACH ROW EXECUTE FUNCTION public.enforce_artist_aesthetic_limit();


--
-- Name: briefs trg_brief_poster_role; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_brief_poster_role BEFORE INSERT OR UPDATE ON public.briefs FOR EACH ROW EXECUTE FUNCTION public.enforce_brief_poster_role();


--
-- Name: follows trg_follow_role_pairs; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_follow_role_pairs BEFORE INSERT ON public.follows FOR EACH ROW EXECUTE FUNCTION public.enforce_follow_role_pairs();


--
-- Name: portfolio_items trg_portfolio_public_limit; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_portfolio_public_limit BEFORE INSERT OR UPDATE ON public.portfolio_items FOR EACH ROW EXECUTE FUNCTION public.enforce_portfolio_public_limit();


--
-- Name: pvr_access_grants trg_pvr_grant_request_type; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_pvr_grant_request_type BEFORE INSERT ON public.pvr_access_grants FOR EACH ROW EXECUTE FUNCTION public.enforce_pvr_grant_request_type();


--
-- Name: shortlists trg_shortlist_owner_role; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_shortlist_owner_role BEFORE INSERT ON public.shortlists FOR EACH ROW EXECUTE FUNCTION public.enforce_shortlist_owner_role();


--
-- Name: visit_requests trg_visit_request_type; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_visit_request_type BEFORE INSERT ON public.visit_requests FOR EACH ROW EXECUTE FUNCTION public.enforce_visit_request_type();


--
-- Name: admin_actions admin_actions_admin_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_actions
    ADD CONSTRAINT admin_actions_admin_id_fkey FOREIGN KEY (admin_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: admin_actions admin_actions_target_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_actions
    ADD CONSTRAINT admin_actions_target_user_id_fkey FOREIGN KEY (target_user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: art_professional_interests art_professional_interests_interest_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_interests
    ADD CONSTRAINT art_professional_interests_interest_id_fkey FOREIGN KEY (interest_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: art_professional_interests art_professional_interests_professional_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_interests
    ADD CONSTRAINT art_professional_interests_professional_id_fkey FOREIGN KEY (professional_id) REFERENCES public.art_professional_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: art_professional_preference_mediums art_professional_preference_mediums_medium_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_preference_mediums
    ADD CONSTRAINT art_professional_preference_mediums_medium_id_fkey FOREIGN KEY (medium_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: art_professional_preference_mediums art_professional_preference_mediums_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_preference_mediums
    ADD CONSTRAINT art_professional_preference_mediums_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.art_professional_preferences(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: art_professional_preferences art_professional_preferences_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_preferences
    ADD CONSTRAINT art_professional_preferences_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.art_professional_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: art_professional_profiles art_professional_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.art_professional_profiles
    ADD CONSTRAINT art_professional_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_aesthetics artist_aesthetics_aesthetic_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_aesthetics
    ADD CONSTRAINT artist_aesthetics_aesthetic_id_fkey FOREIGN KEY (aesthetic_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: artist_aesthetics artist_aesthetics_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_aesthetics
    ADD CONSTRAINT artist_aesthetics_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_cv_entries artist_cv_entries_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_cv_entries
    ADD CONSTRAINT artist_cv_entries_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_material_tags artist_material_tags_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_material_tags
    ADD CONSTRAINT artist_material_tags_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_mediums artist_mediums_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_mediums
    ADD CONSTRAINT artist_mediums_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_mediums artist_mediums_medium_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_mediums
    ADD CONSTRAINT artist_mediums_medium_id_fkey FOREIGN KEY (medium_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: artist_pitch_allowances artist_pitch_allowances_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_pitch_allowances
    ADD CONSTRAINT artist_pitch_allowances_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_platform_intent artist_platform_intent_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_platform_intent
    ADD CONSTRAINT artist_platform_intent_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_profiles artist_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_profiles
    ADD CONSTRAINT artist_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: artist_scale_ranges artist_scale_ranges_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.artist_scale_ranges
    ADD CONSTRAINT artist_scale_ranges_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: brief_images brief_images_brief_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_images
    ADD CONSTRAINT brief_images_brief_id_fkey FOREIGN KEY (brief_id) REFERENCES public.briefs(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: brief_mediums brief_mediums_brief_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_mediums
    ADD CONSTRAINT brief_mediums_brief_id_fkey FOREIGN KEY (brief_id) REFERENCES public.briefs(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: brief_mediums brief_mediums_medium_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_mediums
    ADD CONSTRAINT brief_mediums_medium_id_fkey FOREIGN KEY (medium_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: briefs briefs_posted_by_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.briefs
    ADD CONSTRAINT briefs_posted_by_user_id_fkey FOREIGN KEY (posted_by_user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collection_items collection_items_collection_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_items
    ADD CONSTRAINT collection_items_collection_id_fkey FOREIGN KEY (collection_id) REFERENCES public.collections(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collection_items collection_items_portfolio_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_items
    ADD CONSTRAINT collection_items_portfolio_item_id_fkey FOREIGN KEY (portfolio_item_id) REFERENCES public.portfolio_items(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collections collections_collector_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_collector_id_fkey FOREIGN KEY (collector_id) REFERENCES public.collector_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collector_career_stage_prefs collector_career_stage_prefs_collector_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_career_stage_prefs
    ADD CONSTRAINT collector_career_stage_prefs_collector_id_fkey FOREIGN KEY (collector_id) REFERENCES public.collector_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collector_intents collector_intents_collector_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_intents
    ADD CONSTRAINT collector_intents_collector_id_fkey FOREIGN KEY (collector_id) REFERENCES public.collector_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collector_interests collector_interests_collector_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_interests
    ADD CONSTRAINT collector_interests_collector_id_fkey FOREIGN KEY (collector_id) REFERENCES public.collector_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: collector_interests collector_interests_interest_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_interests
    ADD CONSTRAINT collector_interests_interest_id_fkey FOREIGN KEY (interest_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: collector_profiles collector_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collector_profiles
    ADD CONSTRAINT collector_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: contact_reveals contact_reveals_revealer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_reveals
    ADD CONSTRAINT contact_reveals_revealer_id_fkey FOREIGN KEY (revealer_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: contact_reveals contact_reveals_target_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_reveals
    ADD CONSTRAINT contact_reveals_target_id_fkey FOREIGN KEY (target_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: engagement_events engagement_events_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.engagement_events
    ADD CONSTRAINT engagement_events_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: follows follows_followee_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.follows
    ADD CONSTRAINT follows_followee_id_fkey FOREIGN KEY (followee_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: follows follows_follower_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.follows
    ADD CONSTRAINT follows_follower_id_fkey FOREIGN KEY (follower_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_exhibitions gallery_exhibitions_gallery_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_exhibitions
    ADD CONSTRAINT gallery_exhibitions_gallery_id_fkey FOREIGN KEY (gallery_id) REFERENCES public.gallery_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_locations gallery_locations_gallery_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_locations
    ADD CONSTRAINT gallery_locations_gallery_id_fkey FOREIGN KEY (gallery_id) REFERENCES public.gallery_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_mediums gallery_mediums_gallery_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_mediums
    ADD CONSTRAINT gallery_mediums_gallery_id_fkey FOREIGN KEY (gallery_id) REFERENCES public.gallery_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_mediums gallery_mediums_medium_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_mediums
    ADD CONSTRAINT gallery_mediums_medium_id_fkey FOREIGN KEY (medium_id) REFERENCES public.taxonomy_terms(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: gallery_profiles gallery_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_profiles
    ADD CONSTRAINT gallery_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_roster gallery_roster_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_roster
    ADD CONSTRAINT gallery_roster_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_roster gallery_roster_gallery_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_roster
    ADD CONSTRAINT gallery_roster_gallery_id_fkey FOREIGN KEY (gallery_id) REFERENCES public.gallery_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: gallery_target_career_stages gallery_target_career_stages_gallery_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.gallery_target_career_stages
    ADD CONSTRAINT gallery_target_career_stages_gallery_id_fkey FOREIGN KEY (gallery_id) REFERENCES public.gallery_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: notifications notifications_actor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pitch_portfolio_items pitch_portfolio_items_pitch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitch_portfolio_items
    ADD CONSTRAINT pitch_portfolio_items_pitch_id_fkey FOREIGN KEY (pitch_id) REFERENCES public.pitches(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pitch_portfolio_items pitch_portfolio_items_portfolio_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitch_portfolio_items
    ADD CONSTRAINT pitch_portfolio_items_portfolio_item_id_fkey FOREIGN KEY (portfolio_item_id) REFERENCES public.portfolio_items(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pitch_status_history pitch_status_history_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitch_status_history
    ADD CONSTRAINT pitch_status_history_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: pitch_status_history pitch_status_history_pitch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitch_status_history
    ADD CONSTRAINT pitch_status_history_pitch_id_fkey FOREIGN KEY (pitch_id) REFERENCES public.pitches(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pitches pitches_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitches
    ADD CONSTRAINT pitches_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pitches pitches_brief_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pitches
    ADD CONSTRAINT pitches_brief_id_fkey FOREIGN KEY (brief_id) REFERENCES public.briefs(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: portfolio_items portfolio_items_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.portfolio_items
    ADD CONSTRAINT portfolio_items_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pvr_access_grant_items pvr_access_grant_items_portfolio_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pvr_access_grant_items
    ADD CONSTRAINT pvr_access_grant_items_portfolio_item_id_fkey FOREIGN KEY (portfolio_item_id) REFERENCES public.portfolio_items(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pvr_access_grant_items pvr_access_grant_items_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pvr_access_grant_items
    ADD CONSTRAINT pvr_access_grant_items_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.requests(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: pvr_access_grants pvr_access_grants_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pvr_access_grants
    ADD CONSTRAINT pvr_access_grants_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.requests(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: request_status_history request_status_history_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.request_status_history
    ADD CONSTRAINT request_status_history_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: request_status_history request_status_history_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.request_status_history
    ADD CONSTRAINT request_status_history_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.requests(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: requests requests_recipient_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_recipient_id_fkey FOREIGN KEY (recipient_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: requests requests_requester_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.requests
    ADD CONSTRAINT requests_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: shortlist_items shortlist_items_artist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shortlist_items
    ADD CONSTRAINT shortlist_items_artist_id_fkey FOREIGN KEY (artist_id) REFERENCES public.artist_profiles(user_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: shortlist_items shortlist_items_shortlist_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shortlist_items
    ADD CONSTRAINT shortlist_items_shortlist_id_fkey FOREIGN KEY (shortlist_id) REFERENCES public.shortlists(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: shortlists shortlists_owner_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.shortlists
    ADD CONSTRAINT shortlists_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: thread_messages thread_messages_sender_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_messages
    ADD CONSTRAINT thread_messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: thread_messages thread_messages_thread_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_messages
    ADD CONSTRAINT thread_messages_thread_id_fkey FOREIGN KEY (thread_id) REFERENCES public.threads(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: thread_participants thread_participants_thread_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_participants
    ADD CONSTRAINT thread_participants_thread_id_fkey FOREIGN KEY (thread_id) REFERENCES public.threads(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: thread_participants thread_participants_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_participants
    ADD CONSTRAINT thread_participants_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: threads threads_originating_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.threads
    ADD CONSTRAINT threads_originating_request_id_fkey FOREIGN KEY (originating_request_id) REFERENCES public.requests(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: uploaded_assets uploaded_assets_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.uploaded_assets
    ADD CONSTRAINT uploaded_assets_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: verification_submissions verification_submissions_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verification_submissions
    ADD CONSTRAINT verification_submissions_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: verification_submissions verification_submissions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.verification_submissions
    ADD CONSTRAINT verification_submissions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: visit_requests visit_requests_request_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.visit_requests
    ADD CONSTRAINT visit_requests_request_id_fkey FOREIGN KEY (request_id) REFERENCES public.requests(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: visit_status_history visit_status_history_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.visit_status_history
    ADD CONSTRAINT visit_status_history_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.users(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: visit_status_history visit_status_history_visit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.visit_status_history
    ADD CONSTRAINT visit_status_history_visit_id_fkey FOREIGN KEY (visit_id) REFERENCES public.visit_requests(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--



-- =============================================================================
-- Reference & Prisma Migration Tracking Data
-- =============================================================================

INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('e7754c22-1f23-484d-a0e5-7d245891254a', 'fdf4794f52b273983b20ffd426d767899a3c02ef48dea82425efbd4cfb131f2d', '2026-11-14 19:54:15.498263+05:30', '20260921120000_add_pvr_completed_at', NULL, NULL, '2026-11-14 19:54:15.496706+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('4d133b0f-e39d-47a5-89c5-e591da1428ff', '3c246d447d10960308ac9d46d668d53712f6283e17a0a343e83a430e90faef15', '2026-11-14 19:54:15.288718+05:30', '0001_init', NULL, NULL, '2026-11-14 19:54:15.142557+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('605e3e36-41fc-4a11-aff7-da9949be81cc', '92283c5739673cd1225524e7751e500288d2429ed0ea7537eaa2fd0ab5cba8dc', '2026-11-14 19:54:15.297815+05:30', '20260915115500_add_artist_full_name_and_uploaded_assets', NULL, NULL, '2026-11-14 19:54:15.289351+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('d67bf12e-8ff8-4253-8a53-651bed592ef5', 'd79c8c0efaacb1bd8cf032729226b386bdc9993a74f3bb1473526806ffe0830b', '2026-11-14 19:54:15.530179+05:30', '20261006143000_add_banner_and_collector_fields', NULL, NULL, '2026-11-14 19:54:15.527654+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('5a097dc9-a0e4-42d0-9aca-9a34d4202858', '012f8f123f33789ae04f9cb576d90c12d332d653afb2beaa785d9ab265b255b2', '2026-11-14 19:54:15.303233+05:30', '20260916130000_add_gallery_profile_fields', NULL, NULL, '2026-11-14 19:54:15.298424+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('78755416-6b8d-494e-8a21-e09e94884dfb', 'f506c0b0a647fffcf30f1d0bf8088305fc3c0dd60e7cf520fc01e069f72b4c09', '2026-11-14 19:54:15.500844+05:30', '20260924120000_align_collector_gallery_permission', NULL, NULL, '2026-11-14 19:54:15.498714+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('2eb4ebc9-14d6-4653-8f55-3c9ee837cbe0', 'da920749cb3a977ad5b541f688b2c68c6f415ab5064b657dace108bd3fed923f', '2026-11-14 19:54:15.307617+05:30', '20260916142000_add_art_professional_profile_fields', NULL, NULL, '2026-11-14 19:54:15.304205+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('95c1ab40-cbc7-49ca-8841-ea78bdd79fba', '036b1f949fd6a6069dad6667cda58b2c18ba9f8e769f0b938a0dc4f7c3f914a7', '2026-11-14 19:54:15.330732+05:30', '20260916153000_add_collector_profile_fields', NULL, NULL, '2026-11-14 19:54:15.308393+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('00019a2d-7724-4511-b29a-aab963fd3083', '6b8c930437c955f5dc4e787d83905318487dfd9b8a5d85290996b547a895251c', '2026-11-14 19:54:15.360229+05:30', '20260916170000_expand_cv_entry_types', NULL, NULL, '2026-11-14 19:54:15.338345+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('72cdf913-83f9-4008-ac92-fe60518b2b07', 'ac55dbbdbb2140060d5c3a13e6dea99960df93f98cdbeedf76fdba9a68a68f72', '2026-11-14 19:54:15.505201+05:30', '20260924130000_add_collection_type', NULL, NULL, '2026-11-14 19:54:15.501278+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('d02e5978-3510-4946-8e55-c5fea5e7f22c', '1ec6b17633c8fd729f63186479cec64132845078a38a56e0408885d89a2f932b', '2026-11-14 19:54:15.38742+05:30', '20260916173000_add_artist_opportunity_fields', NULL, NULL, '2026-11-14 19:54:15.366373+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('95e42165-dfb4-4568-ba0f-65599488aa8f', '3051035417c6b12fb858d3efb86348cc658a82fb00c20bba77ca278b83d1ceb6', '2026-11-14 19:54:15.416394+05:30', '20260916175500_add_artist_pitch_package', NULL, NULL, '2026-11-14 19:54:15.39437+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('35d6ae6f-218f-41ec-8a11-e1b948c2f5cf', '5d8568bc095910568865af7d667a6bc42d312302925a401ff9e926057dd6994d', '2026-11-14 19:54:15.464615+05:30', '20260917183000_add_pvr_notes_and_documents', NULL, NULL, '2026-11-14 19:54:15.423206+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('d5d46a03-1360-4d2f-ac0a-0fe30b4cac42', '6499b9517f32728ba976166dbc7d620d15098f1eede6f507347f72a85b0f742b', '2026-11-14 19:54:15.509755+05:30', '20260924145000_add_user_settings_and_verification_evidence_details', NULL, NULL, '2026-11-14 19:54:15.506253+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('be23b667-ac13-4264-ae21-9c8deabd2419', 'a871970d3bbf8b95d7747e08f8253666133e6ae3c9b75e9ebe2999929de595d5', '2026-11-14 19:54:15.489695+05:30', '20260919113000_gallery_dashboard_enhancements', NULL, NULL, '2026-11-14 19:54:15.472935+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('dc092381-4581-498b-900b-c97d51e807bb', 'b3e53f6007add63523117ad0649e1125f383ca37bc04af92f537280fc50bed86', '2026-11-14 19:54:15.49393+05:30', '20260919152000_add_roster_status', NULL, NULL, '2026-11-14 19:54:15.490581+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('ed7f04cc-673e-49d9-aa97-6f2c72972cf5', '11961e5ec2e8030d88330acba3bb9b97cb99f8a2ba0eaddf4d806530649005d2', '2026-11-14 19:54:15.496255+05:30', '20260919175000_add_shortlisted_pitch_status_and_notes', NULL, NULL, '2026-11-14 19:54:15.494586+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('f8556e2b-fc57-4725-969b-e9a5d2f542f8', '941bb83b9f3ec8b741cf84f4c6301e17236eceb5bb120ea52ccacdd839e58122', '2026-11-14 19:54:15.512711+05:30', '20260926120000_align_effective_interaction_policy', NULL, NULL, '2026-11-14 19:54:15.510455+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('cebd1e3a-26ca-46bf-9d2e-38c815eaaacb', 'd5494afeaeec108c5b42798eaa5462195263fe355bb91ecb7aa206c936eb82dd', '2026-11-14 19:54:15.519883+05:30', '20260926150000_add_persisted_notifications', NULL, NULL, '2026-11-14 19:54:15.51324+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('2c816914-0150-4bbf-8d5f-68164cacf3bc', 'e40cf661eae5922c2cd4209cf99aee113aae068d7fc7bf8c24f3937a49a2b8d7', '2026-11-14 19:54:15.523565+05:30', '20261002143659_disable_strict_follow_roles', NULL, NULL, '2026-11-14 19:54:15.520335+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) VALUES ('891b2ade-6008-4a86-aff8-b4529097b54d', '178db798f16b4b24dd88d36a4d95abfe99f1edbddee6032fbd65b65615983c09', '2026-11-14 19:54:15.527039+05:30', '20261002160000_add_artist_run_space_enum', NULL, NULL, '2026-11-14 19:54:15.524568+05:30', 1) ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('artist', 'artist', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('artist', 'gallery', 'pitch_only') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('artist', 'art_professional', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('artist', 'collector', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('gallery', 'artist', 'open') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('gallery', 'gallery', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('gallery', 'art_professional', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('gallery', 'collector', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('art_professional', 'artist', 'open') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('art_professional', 'gallery', 'open') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('art_professional', 'art_professional', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('art_professional', 'collector', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('collector', 'artist', 'request_only') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('collector', 'gallery', 'request_only') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('collector', 'art_professional', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.interaction_permissions (from_role, to_role, mode) VALUES ('collector', 'collector', 'blocked') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('3e278303-b963-4aeb-9a63-bd03a9920fcc', 'medium', 'Painting') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('9beb078e-1686-4912-be61-e5c1dd862261', 'medium', 'Drawing') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('5bb85323-fdba-46f2-b17e-5816af6d7c8a', 'medium', 'Printmaking') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('f800f208-5d96-44bb-807c-e3cbf3dd4b81', 'medium', 'Photography') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('79e1c08c-62ee-486f-b129-dd4a74073402', 'medium', 'Sculpture') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('e935cc0f-2c49-4e64-8036-10463146a0cc', 'medium', 'Ceramics') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('975f9198-79f9-442d-b2bf-080ba0fcd852', 'medium', 'Textile / Fibre') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('2bdd3417-1e68-47d9-9f97-ed97589d10ca', 'medium', 'Jewellery / Metalwork') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('a54be679-ca5b-44c0-8478-70fed277217b', 'medium', 'Glass') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('8269f24a-6e8d-45a1-aac7-c8d7ee3ee97a', 'medium', 'Video / Film') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('069b8938-807d-4a17-bef7-dab710b82ead', 'medium', 'Performance') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('d568f2b8-a0f1-4b9e-91b8-f9018ebc1304', 'medium', 'Digital / New Media') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('f9d1d07a-a517-4a13-b922-782ef001c491', 'medium', 'Installation') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('a292074f-11af-49c5-be54-537c109efcdd', 'medium', 'Mixed Media') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('11ef7564-cb61-471c-bcee-fc0d11baef54', 'medium', 'Collage / Assemblage') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('a90a064e-8174-4b94-990b-822ec32a03e7', 'medium', 'Illustration') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('e1fe985e-781a-4750-9c98-5fc2b096da84', 'medium', 'Street Art / Muralism') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('ee8a4678-2cf7-4c6e-8d4f-6c5e56af90c1', 'medium', 'Sound Art') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('657033dd-cb44-4eb9-9892-5f4478c11dc4', 'medium', 'Other') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('cad99ffd-1d23-43de-8a5c-b4cb12c9f1f6', 'aesthetic', 'Abstract') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('a137f811-3975-4e35-bebe-667473c9c2f8', 'aesthetic', 'Figurative') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('e86e01e4-26cd-4338-8ffd-61946448fa3f', 'aesthetic', 'Conceptual') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('3d0daac5-2d10-4f84-89a4-847b493033d4', 'aesthetic', 'Minimalist') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('0b002982-f919-4561-a2ca-621f8cf53358', 'aesthetic', 'Surrealist') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('e0406fb3-a17b-4254-8a2c-602b8661cdda', 'aesthetic', 'Expressionist') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('d2d5f039-9f1e-4067-bc24-64da667cb808', 'aesthetic', 'Geometric') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('2c218116-46f4-45da-aa2e-aca04c35a230', 'aesthetic', 'Landscape / Plein Air') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('fb6dd2ac-979e-4921-b2b6-a23de542b1fb', 'aesthetic', 'Portrait') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('64e213f2-dff3-4f8d-8958-33173c3ead68', 'aesthetic', 'Still Life') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('9a6babb3-39f0-4ce8-be4a-c6c8ffcc17b6', 'aesthetic', 'Political / Activist') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('5b50145e-8fe4-4ece-a10a-5fcceee4aa88', 'aesthetic', 'Feminist') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('07235950-411e-43f9-8020-0bb45460efe2', 'aesthetic', 'Ecological / Environmental') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('a1803b34-8e0f-4167-a988-0551d56fb220', 'aesthetic', 'Postcolonial / Diasporic') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('acae7ebe-d98b-4f9b-9263-e3c9fb46124e', 'aesthetic', 'Psychedelic') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('c69cdef2-5b47-4e8e-84ae-41eafbe497ab', 'aesthetic', 'Dark / Gothic') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('3e8901d1-4ee4-45c9-9c0c-397e4f6ca1e9', 'aesthetic', 'Playful / Whimsical') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('ed8502c0-3741-4cfe-b7a0-dc41d594511a', 'aesthetic', 'Craft-led') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('fa1f645a-9a61-4547-9e5f-1f3d2ae354ad', 'aesthetic', 'Process-led') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('6a72dafc-c954-48a0-aa56-b0bbcfdcd0b1', 'aesthetic', 'Text-based') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('3f8bbada-03c6-46f7-a279-7889bced09e9', 'aesthetic', 'Archive / Document') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('0de65c5f-26fc-486d-b883-c27f8c366af5', 'aesthetic', 'Participatory') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('33b384ff-b688-439c-8030-24f38fc2f973', 'aesthetic', 'Site-specific') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('5a60d2a4-c00c-4e14-8b72-1174114fddc5', 'interest', 'Emerging Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('7dc94272-65f1-47ae-b310-be99f6e7934a', 'interest', 'Mid-Career Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('ac0ec2ea-1cad-47cf-95d9-d5c74795a627', 'interest', 'Established Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('504a4df8-7024-42c4-83eb-da28450ed293', 'interest', 'LGBTQ+ Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('360446ce-d2f2-48f0-9b65-3e1187ab4f8b', 'interest', 'Artists of Colour') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('e6be491f-2840-422f-81bb-e2805bec95cd', 'interest', 'Women Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('c635a2e4-1b20-4cd1-9966-eefac187195c', 'interest', 'South Asian Art') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('56c46ae1-da42-45a4-a732-7595cd560261', 'interest', 'African Contemporary') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('3e70004a-1a8c-4ecf-a7e2-68a929e2c974', 'interest', 'Latin American Art') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('0df9b7e8-4282-441b-9cbe-f9effef5825d', 'interest', 'Indigenous Art') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('6633c4f1-1415-4384-81b3-e09dd01f5060', 'interest', 'Outsider Art') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('b4175313-e469-4c3d-a7b1-fcdee0c30fe3', 'interest', 'Self-taught Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('50d2b606-ab68-448e-8659-09a36440f5ac', 'interest', 'UK-based Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('37dac5e7-7dea-43d0-8615-a2b021871adf', 'interest', 'International Artists') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('02a5e29e-60c4-4e75-9381-1274292d4b7a', 'interest', 'Digital Art NFT') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('48b517e9-8938-471e-8a17-01652a134ae5', 'interest', 'Sustainable Practice') ON CONFLICT DO NOTHING;
INSERT INTO public.taxonomy_terms (id, category, label) VALUES ('2f44196b-7776-41ee-95dd-d7a84e9b491a', 'interest', 'Community-engaged Practice') ON CONFLICT DO NOTHING;

SELECT pg_catalog.set_config('search_path', 'public', false);
