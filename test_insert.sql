-- Test script: Insert a comment and let the trigger handle moderation automatically

-- Option 1: Insert without specifying ID (let DB generate UUID)
INSERT INTO public.comments (original_text)
VALUES ('This is a safe test comment');

-- Option 2: Insert with specific ID (if you want to use it in curl later)
INSERT INTO public.comments (id, original_text)
VALUES ('550e8400-e29b-41d4-a716-446655440000', 'This is a safe test comment');

-- Option 3: Insert multiple test comments
INSERT INTO public.comments (original_text)
VALUES 
  ('This is a safe and friendly comment'),
  ('Hello world, this is great!'),
  ('I love this product');

-- Check results after a few seconds
SELECT id, original_text, moderation_status, ai_result
FROM public.comments
ORDER BY created_at DESC
LIMIT 10;

