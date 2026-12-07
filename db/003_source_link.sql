-- Entries Claude creates while sorting the inbox point back to the capture they came from.
ALTER TABLE public.items ADD COLUMN IF NOT EXISTS source_id uuid REFERENCES public.items(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS items_source_idx ON public.items (source_id) WHERE source_id IS NOT NULL;
