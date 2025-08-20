/*
          # [Data Population]
          Adds placeholder videos to existing courses.

          ## Query Description: [This script inserts 5 placeholder video records for each of the 3 main courses (Python, Java, Web Dev). This is non-destructive and simply adds new rows to the `course_videos` table. The video URLs are placeholders and can be updated later.]
          
          ## Metadata:
          - Schema-Category: ["Data"]
          - Impact-Level: ["Low"]
          - Requires-Backup: [false]
          - Reversible: [true]
          
          ## Structure Details:
          - Tables affected: `course_videos`
          
          ## Security Implications:
          - RLS Status: [Unaffected]
          - Policy Changes: [No]
          - Auth Requirements: [None]
          
          ## Performance Impact:
          - Indexes: [Unaffected]
          - Triggers: [Unaffected]
          - Estimated Impact: [Negligible. Adds 15 rows to the table.]
          */

-- Use the specific UUIDs for the courses created in the initial schema
-- NOTE: If your course UUIDs are different, you must replace them here.
-- Python Course ID: 'a1b2c3d4-e5f6-7890-1234-567890abcdef'
-- Java Course ID: 'b2c3d4e5-f6a7-8901-2345-67890abcdef0'
-- Web Dev Course ID: 'c3d4e5f6-a7b8-9012-3456-7890abcdef01'

INSERT INTO public.course_videos (course_id, order_index, title, description, video_url, points_reward)
VALUES
    -- Python Videos
    ('a1b2c3d4-e5f6-7890-1234-567890abcdef', 1, 'Introduction to Python', 'Setting up your environment and your first "Hello, World!" program.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('a1b2c3d4-e5f6-7890-1234-567890abcdef', 2, 'Variables and Data Types', 'Learn about strings, integers, and other fundamental data types.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('a1b2c3d4-e5f6-7890-1234-567890abcdef', 3, 'Control Flow: If/Else Statements', 'Understand how to make decisions in your code.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('a1b2c3d4-e5f6-7890-1234-567890abcdef', 4, 'Loops: For and While', 'Master the art of repetition to automate tasks.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('a1b2c3d4-e5f6-7890-1234-567890abcdef', 5, 'Introduction to Functions', 'Learn how to write reusable blocks of code.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),

    -- Java Videos
    ('b2c3d4e5-f6a7-8901-2345-67890abcdef0', 1, 'Java Fundamentals', 'Setting up JDK and understanding the main method.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('b2c3d4e5-f6a7-8901-2345-67890abcdef0', 2, 'Object-Oriented Programming Basics', 'Learn about classes, objects, and constructors.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('b2c3d4e5-f6a7-8901-2345-67890abcdef0', 3, 'Inheritance and Polymorphism', 'Key concepts of OOP explained simply.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('b2c3d4e5-f6a7-8901-2345-67890abcdef0', 4, 'Java Collections Framework', 'Introduction to Lists and Maps.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('b2c3d4e5-f6a7-8901-2345-67890abcdef0', 5, 'Handling Exceptions', 'Learn how to write robust code with try-catch blocks.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),

    -- Web Development Videos
    ('c3d4e5f6-a7b8-9012-3456-7890abcdef01', 1, 'HTML5 Crash Course', 'The skeleton of every website. Learn the essential tags.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('c3d4e5f6-a7b8-9012-3456-7890abcdef01', 2, 'CSS Fundamentals', 'Styling your websites with colors, fonts, and layouts.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('c3d4e5f6-a7b8-9012-3456-7890abcdef01', 3, 'Introduction to Flexbox', 'A modern way to create complex layouts easily.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('c3d4e5f6-a7b8-9012-3456-7890abcdef01', 4, 'JavaScript DOM Manipulation', 'Making your websites interactive.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10),
    ('c3d4e5f6-a7b8-9012-3456-7890abcdef01', 5, 'Fetching Data with APIs', 'Learn how to load dynamic data into your web pages.', 'https://www.w3schools.com/html/mov_bbb.mp4', 10);
