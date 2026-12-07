-- Daftar database schema (Neon Postgres, database: neondb)
-- Prerequisites on the branch: Neon Auth (Better Auth) and the Data API with Neon Auth,
-- which create auth.user_id() and the `authenticated` role.
-- Every table is protected by row-level security: a signed-in user only ever sees their own rows.

CREATE TABLE public.folders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  name text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
  color smallint NOT NULL DEFAULT 0 CHECK (color BETWEEN 0 AND 5),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  kind text NOT NULL DEFAULT 'note' CHECK (kind IN ('note','todo','event','contact')),
  title text NOT NULL DEFAULT '' CHECK (char_length(title) <= 300),
  body text NOT NULL DEFAULT '' CHECK (char_length(body) <= 20000),
  folder_id uuid REFERENCES public.folders(id) ON DELETE SET NULL,
  tags text[] NOT NULL DEFAULT '{}',
  date date,                       -- note: its day · todo: due date · event: the date
  time text CHECK (time IS NULL OR time ~ '^[0-2][0-9]:[0-5][0-9]$'),
  yearly boolean NOT NULL DEFAULT false,   -- event repeats every year
  done boolean NOT NULL DEFAULT false,
  email text NOT NULL DEFAULT '' CHECK (char_length(email) <= 200),
  phone text NOT NULL DEFAULT '' CHECK (char_length(phone) <= 50),
  pinned boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- One encrypted blob per user. Encrypted in the browser (PBKDF2 + AES-GCM); the passphrase is never sent.
CREATE TABLE public.vault (
  user_id text PRIMARY KEY DEFAULT auth.user_id(),
  salt text NOT NULL,
  iv text NOT NULL,
  ct text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX items_user_date_idx ON public.items (user_id, date);
CREATE INDEX folders_user_idx ON public.folders (user_id);

CREATE OR REPLACE FUNCTION public.touch_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := now(); RETURN NEW; END $$;
CREATE TRIGGER items_touch BEFORE UPDATE ON public.items FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER vault_touch BEFORE UPDATE ON public.vault FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

ALTER TABLE public.folders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vault ENABLE ROW LEVEL SECURITY;

CREATE POLICY own_folders ON public.folders FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());
CREATE POLICY own_items ON public.items FOR ALL TO authenticated
  USING (user_id = auth.user_id())
  WITH CHECK (user_id = auth.user_id() AND (folder_id IS NULL OR EXISTS (
    SELECT 1 FROM public.folders f WHERE f.id = folder_id AND f.user_id = auth.user_id())));
CREATE POLICY own_vault ON public.vault FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());
