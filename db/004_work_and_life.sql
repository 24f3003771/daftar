-- SME pipeline, activity log (for targets), money, goals, habits and per-user preferences.
-- Every table is private to its owner through row-level security, like the rest of Daftar.

CREATE TABLE IF NOT EXISTS public.smes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  company text NOT NULL CHECK (char_length(company) BETWEEN 1 AND 200),
  owner text NOT NULL DEFAULT '' CHECK (char_length(owner) <= 200),
  phone text NOT NULL DEFAULT '' CHECK (char_length(phone) <= 50),
  email text NOT NULL DEFAULT '' CHECK (char_length(email) <= 200),
  sector text NOT NULL DEFAULT '' CHECK (char_length(sector) <= 80),
  city text NOT NULL DEFAULT '' CHECK (char_length(city) <= 80),
  area text NOT NULL DEFAULT '' CHECK (char_length(area) <= 120),
  turnover text NOT NULL DEFAULT 'unknown' CHECK (turnover IN ('unknown','lt5','5-25','25-100','100+')),
  staff integer CHECK (staff BETWEEN 0 AND 1000000),
  years integer CHECK (years BETWEEN 0 AND 200),
  programme text NOT NULL DEFAULT 'tbd' CHECK (programme IN ('tbd','liftoff','accelerate','liftoff-ai','not-fit')),
  source text NOT NULL DEFAULT '' CHECK (char_length(source) <= 80),
  referred_by text NOT NULL DEFAULT '' CHECK (char_length(referred_by) <= 200),
  stage text NOT NULL DEFAULT 'found' CHECK (stage IN ('found','screened','met','pitched','applied','onboarded','dropped')),
  next_action text NOT NULL DEFAULT '' CHECK (char_length(next_action) <= 300),
  next_date date,
  last_contact date,
  notes text NOT NULL DEFAULT '' CHECK (char_length(notes) <= 20000),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Every call, message, meeting, pitch and stage change: the source for the targets dashboard.
CREATE TABLE IF NOT EXISTS public.sme_activity (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  sme_id uuid NOT NULL REFERENCES public.smes(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('call','message','meet','pitch','stage','note')),
  stage text CHECK (stage IS NULL OR stage IN ('found','screened','met','pitched','applied','onboarded','dropped')),
  on_date date NOT NULL DEFAULT current_date,
  note text NOT NULL DEFAULT '' CHECK (char_length(note) <= 2000),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.money (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  on_date date NOT NULL DEFAULT current_date,
  kind text NOT NULL CHECK (kind IN ('in','out')),
  amount numeric(12,2) NOT NULL CHECK (amount > 0 AND amount < 100000000),
  category text NOT NULL DEFAULT '' CHECK (char_length(category) <= 60),
  note text NOT NULL DEFAULT '' CHECK (char_length(note) <= 500),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 200),
  why text NOT NULL DEFAULT '' CHECK (char_length(why) <= 2000),
  target_date date,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','done','paused')),
  milestones jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(milestones) = 'array' AND pg_column_size(milestones) < 20000),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.habits (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  name text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 80),
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.habit_ticks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  habit_id uuid NOT NULL REFERENCES public.habits(id) ON DELETE CASCADE,
  day date NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (habit_id, day)
);

-- One row per user: targets, money goal and other settings.
CREATE TABLE IF NOT EXISTS public.prefs (
  user_id text PRIMARY KEY DEFAULT auth.user_id(),
  data jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(data) = 'object' AND pg_column_size(data) < 20000),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS smes_user_idx ON public.smes (user_id, next_date);
CREATE INDEX IF NOT EXISTS sme_activity_user_idx ON public.sme_activity (user_id, on_date);
CREATE INDEX IF NOT EXISTS sme_activity_sme_idx ON public.sme_activity (sme_id);
CREATE INDEX IF NOT EXISTS money_user_idx ON public.money (user_id, on_date);
CREATE INDEX IF NOT EXISTS goals_user_idx ON public.goals (user_id);
CREATE INDEX IF NOT EXISTS habits_user_idx ON public.habits (user_id);
CREATE INDEX IF NOT EXISTS habit_ticks_user_idx ON public.habit_ticks (user_id, day);

CREATE TRIGGER smes_touch BEFORE UPDATE ON public.smes FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER goals_touch BEFORE UPDATE ON public.goals FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER prefs_touch BEFORE UPDATE ON public.prefs FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

ALTER TABLE public.smes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sme_activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.money ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habit_ticks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prefs ENABLE ROW LEVEL SECURITY;

CREATE POLICY own_smes ON public.smes FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());
CREATE POLICY own_sme_activity ON public.sme_activity FOR ALL TO authenticated
  USING (user_id = auth.user_id())
  WITH CHECK (user_id = auth.user_id() AND EXISTS (SELECT 1 FROM public.smes s WHERE s.id = sme_id AND s.user_id = auth.user_id()));
CREATE POLICY own_money ON public.money FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());
CREATE POLICY own_goals ON public.goals FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());
CREATE POLICY own_habits ON public.habits FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());
CREATE POLICY own_habit_ticks ON public.habit_ticks FOR ALL TO authenticated
  USING (user_id = auth.user_id())
  WITH CHECK (user_id = auth.user_id() AND EXISTS (SELECT 1 FROM public.habits h WHERE h.id = habit_id AND h.user_id = auth.user_id()));
CREATE POLICY own_prefs ON public.prefs FOR ALL TO authenticated
  USING (user_id = auth.user_id()) WITH CHECK (user_id = auth.user_id());

GRANT SELECT, INSERT, UPDATE, DELETE ON public.smes, public.sme_activity, public.money, public.goals, public.habits, public.habit_ticks, public.prefs TO authenticated;
