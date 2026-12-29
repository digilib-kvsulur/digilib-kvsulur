-- Refresh Grade 7 Science to NCERT Curiosity (2026-27) and add original
-- chapter lessons/practice. Existing chapter row IDs are retained for 1-6;
-- new chapters 7-12 are added. Study materials stay pending for staff review.

DO $$
DECLARE
  v_uploader uuid;
  v_item jsonb;
  v_items jsonb := $items$[
    {"n":1,"ch":"Chapter 1 – The Ever-Evolving World of Science","topic":"Science is a way to ask testable questions, make observations, compare evidence, and revise explanations. Separate an observation from an inference, and keep a fair test focused on one changed factor while recording what is measured. Scientific ideas grow when evidence is shared and checked.","q":"Which is an observation rather than an inference?","opts":["The liquid changed from clear to blue.","The liquid changed because it dislikes the container.","The liquid must be dangerous because it is blue."],"a":0,"why":"A colour change can be directly observed. The other statements add explanations that need evidence."},
    {"n":2,"ch":"Chapter 2 – Exploring Substances: Acidic, Basic, and Neutral","topic":"Indicators help compare substances without tasting them. Litmus is one example: an acidic solution turns blue litmus red, while a basic solution turns red litmus blue. A neutral solution does not produce either change. Use small quantities, labels, and safe handling when investigating household samples.","q":"What does blue litmus typically do in an acidic solution?","opts":["Turns red","Stays blue in every case","Turns green"],"a":0,"why":"Acids turn blue litmus red; indicators should be used instead of tasting a substance."},
    {"n":3,"ch":"Chapter 3 – Electricity: Circuits and their Components","topic":"A simple circuit needs a cell, conducting paths, and a component such as a lamp in a closed loop. A switch opens or closes the path. Conductors allow current to pass more readily than insulators. Compare materials only in a low-voltage classroom circuit under teacher supervision; never use mains electricity for student experiments.","q":"Why does a lamp in a simple circuit light only when the path is closed?","opts":["A closed path lets current flow through the lamp.","The switch creates extra light by itself.","An open path sends current around the gap."],"a":0,"why":"A continuous conducting loop lets current pass through the lamp. An open gap breaks the path."},
    {"n":4,"ch":"Chapter 4 – The World of Metals and Non-metals","topic":"Materials can be compared by properties such as lustre, strength, malleability, ductility, and electrical conduction. Many metals conduct electricity and can be shaped, while many non-metals do not; exceptions mean observations matter more than memorised absolutes. Use property evidence to choose a material for a purpose.","q":"Why is a metal commonly used for the conducting part of a wire?","opts":["Many metals conduct electricity well.","All metals are transparent.","Metals prevent every change in a circuit."],"a":0,"why":"Electrical conduction is a useful property of many metals. The other statements are not general properties."},
    {"n":5,"ch":"Chapter 5 – Changes Around Us: Physical and Chemical","topic":"A physical change alters form, size, or state without making a new substance; a chemical change forms substances with different properties. Reversibility can be a clue but is not a complete test by itself. Look for evidence such as gas formation, a lasting colour change, or a new solid, and explain what the evidence supports.","q":"Which observation is strongest evidence that a chemical change may have occurred?","opts":["A new gas forms during the change.","A paper sheet is folded.","Ice changes shape while being moved."],"a":0,"why":"Gas formation can indicate a new substance, while folding and reshaping do not by themselves show a chemical change."},
    {"n":6,"ch":"Chapter 6 – Adolescence: A Stage of Growth and Change","topic":"Adolescence is a normal stage of growth that includes physical, emotional, and social changes. The timing and pace differ from person to person. Reliable health information, balanced routines, personal hygiene, privacy, and respectful support from a trusted adult can help. Do not compare bodies or treat one person's timeline as a rule for everyone.","q":"Which statement about adolescent development is accurate?","opts":["The timing and pace of changes can differ between people.","Everyone develops at exactly the same age and rate.","Changes mean a person has done something wrong."],"a":0,"why":"Growth varies. Developmental changes are a normal part of adolescence and are not a reason for shame."},
    {"n":7,"ch":"Chapter 7 – Heat Transfer in Nature","topic":"Heat moves from a warmer region to a cooler one. Conduction transfers heat through contact, convection transfers heat through the movement of fluids, and radiation transfers energy without needing a material medium. In a real setting, more than one method can act at once; identify the main process from the situation.","q":"How does energy from the Sun travel through space to Earth?","opts":["Radiation","Conduction through air","Convection through a solid"],"a":0,"why":"Radiation can travel through empty space, unlike conduction or convection."},
    {"n":8,"ch":"Chapter 8 – Measurement of Time and Motion","topic":"Motion describes a change in position over time. Distance is the path travelled; time records how long the motion takes. For uniform motion, speed = distance/time. Use consistent units, state the reference point, and distinguish a measured result from a guess. Repeated measurements can reveal variation and improve confidence.","q":"A cyclist travels 60 m in 12 s at uniform speed. What is the speed?","opts":["5 m/s","72 m/s","0.2 m/s"],"a":0,"why":"Speed = distance/time = 60/12 = 5 m/s."},
    {"n":9,"ch":"Chapter 9 – Life Processes in Animals","topic":"Animals need processes that obtain food, release energy, transport materials, and remove wastes. Digestion breaks complex food into simpler substances; respiration releases usable energy in cells; transport moves materials; excretion removes metabolic wastes. These processes work together, so trace both the substance and the organ/system involved.","q":"Which process breaks complex food into simpler substances the body can absorb?","opts":["Digestion","Excretion","Circulation"],"a":0,"why":"Digestion breaks food down so useful substances can be absorbed and used by the body."},
    {"n":10,"ch":"Chapter 10 – Life Processes in Plants","topic":"Plants exchange gases and water with their surroundings and make food through photosynthesis. In photosynthesis, light energy supports the formation of glucose from carbon dioxide and water, with oxygen released. Roots, stems, and leaves have different roles in uptake, transport, and food production. Relate a structure to the job it performs.","q":"Which gas do green plants take in as a raw material for photosynthesis?","opts":["Carbon dioxide","Oxygen only","Nitrogen from every leaf surface"],"a":0,"why":"Carbon dioxide and water are used to form glucose during photosynthesis; oxygen is released."},
    {"n":11,"ch":"Chapter 11 – Light: Shadows and Reflections","topic":"Light travels in straight lines through a uniform medium. An opaque object can block light and form a shadow; the shadow's size and position depend on the light source, object, and screen. A smooth surface gives regular reflection, while a rough surface scatters reflected light in many directions. Draw a labelled setup to explain an observation.","q":"What is needed to form a clear shadow on a screen?","opts":["A light source, an opaque object, and a screen","Only a transparent object","A screen with no light source"],"a":0,"why":"A shadow forms where an opaque object blocks light travelling from a source toward a screen."},
    {"n":12,"ch":"Chapter 12 – Earth, Moon, and the Sun","topic":"The Moon shines by reflecting sunlight. As the Moon moves around Earth, the visible sunlit portion changes, producing phases. Earth rotates once in about a day, giving the cycle of day and night; Earth's revolution around the Sun and its tilted axis relate to the yearly seasonal pattern. Use a model with a light source and spheres to track positions.","q":"Why do the Moon's phases change during the month?","opts":["We see different portions of its sunlit half as it orbits Earth.","The Moon makes its own light and switches it on and off.","Earth's shadow covers the Moon every night."],"a":0,"why":"The Moon reflects sunlight; changing positions alter how much of the lit half is visible from Earth."}
  ]$items$::jsonb;
BEGIN
  SELECT id INTO v_uploader FROM public.profiles WHERE role = 'admin' ORDER BY created_at ASC LIMIT 1;
  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin profile found; skipping Grade 7 Science refresh.';
    RETURN;
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    UPDATE public.ncert_books
    SET book_name = 'Curiosity – Grade 7',
        chapter_title = v_item->>'ch',
        file_url = 'https://ncert.nic.in/textbook/pdf/gecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf'
    WHERE class_number = '7' AND subject = 'Science'
      AND chapter_number = (v_item->>'n')::integer;

    IF NOT EXISTS (
      SELECT 1 FROM public.ncert_books
      WHERE class_number = '7' AND subject = 'Science'
        AND book_name = 'Curiosity – Grade 7'
        AND chapter_number = (v_item->>'n')::integer
    ) THEN
      INSERT INTO public.ncert_books (class_number, subject, book_name, chapter_title, chapter_number, file_url)
      VALUES ('7', 'Science', 'Curiosity – Grade 7', v_item->>'ch', (v_item->>'n')::integer,
        'https://ncert.nic.in/textbook/pdf/gecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf');
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM public.study_materials m WHERE m.student_class = '7'
        AND m.subject = 'Science' AND m.chapter_title = v_item->>'ch'
        AND m.resource_type = 'chapter_lesson' AND m.academic_session = '2026-27'
        AND m.title = 'Grade 7 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Lesson'
    ) THEN
      INSERT INTO public.study_materials (
        title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content,
        file_url, file_type, uploaded_by, review_status
      ) VALUES (
        'Grade 7 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Lesson',
        'Original chapter lesson based on the NCERT Curiosity Grade 7 textbook, 2026-27 reprint.',
        'Science', '7', v_item->>'ch', 'chapter_lesson', '2026-27',
        'NCERT Curiosity – Grade 7 (Reprint 2026-27)',
        'https://ncert.nic.in/textbook/pdf/gecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf',
        '# ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || E'\n\n## Key ideas\n' || (v_item->>'topic') || E'\n\n## Check your understanding\n' || (v_item->>'q'),
        'internal://markdown', 'text/markdown', v_uploader, 'pending'
      );
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM public.study_materials m WHERE m.student_class = '7'
        AND m.subject = 'Science' AND m.chapter_title = v_item->>'ch'
        AND m.resource_type = 'chapter_practice' AND m.academic_session = '2026-27'
        AND m.title = 'Grade 7 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Original Practice'
    ) THEN
      INSERT INTO public.study_materials (
        title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content,
        file_url, file_type, uploaded_by, review_status
      ) VALUES (
        'Grade 7 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Original Practice',
        'Original DLMS question, not an official or previous-year question.',
        'Science', '7', v_item->>'ch', 'chapter_practice', '2026-27',
        'Original DLMS content; chapter reference: NCERT Curiosity Grade 7',
        'https://ncert.nic.in/textbook/pdf/gecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf',
        jsonb_build_object(
          'instructions', 'Choose one answer. This is an original DLMS practice question, not a textbook or board question.',
          'questions', jsonb_build_array(jsonb_build_object(
            'prompt', v_item->>'q',
            'options', jsonb_build_array(v_item->'opts'->>0, v_item->'opts'->>1, v_item->'opts'->>2),
            'correct_index', (v_item->>'a')::integer,
            'explanation', v_item->>'why'
          ))
        )::text,
        'internal://markdown', 'application/json', v_uploader, 'pending'
      );
    END IF;
  END LOOP;
END;
$$;
