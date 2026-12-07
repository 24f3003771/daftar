-- Inbox images: one row per image, attached to an item (inbox entries are notes tagged 'inbox').
-- Images are resized in the browser (WebP/JPEG, max ~1800px) and stored as data URLs, plus a small thumbnail.
CREATE TABLE IF NOT EXISTS public.attachments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL DEFAULT auth.user_id(),
  item_id uuid NOT NULL REFERENCES public.items(id) ON DELETE CASCADE,
  mime text NOT NULL CHECK (mime IN ('image/webp','image/jpeg','image/png')),
  w integer CHECK (w BETWEEN 1 AND 10000),
  h integer CHECK (h BETWEEN 1 AND 10000),
  thumb text NOT NULL CHECK (thumb LIKE 'data:image/%' AND char_length(thumb) <= 150000),
  data text NOT NULL CHECK (data LIKE 'data:image/%' AND char_length(data) <= 3000000),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS attachments_user_item_idx ON public.attachments (user_id, item_id);
ALTER TABLE public.attachments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS own_attachments ON public.attachments;
CREATE POLICY own_attachments ON public.attachments FOR ALL TO authenticated
  USING (user_id = auth.user_id())
  WITH CHECK (user_id = auth.user_id() AND EXISTS (
    SELECT 1 FROM public.items i WHERE i.id = item_id AND i.user_id = auth.user_id()));
GRANT SELECT, INSERT, UPDATE, DELETE ON public.attachments TO authenticated;
