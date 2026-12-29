-- Refresh Grade 8 Science to NCERT Curiosity (2026-27) and add original
-- chapter lessons/practice. Existing chapter row IDs are retained for 1-10;
-- new chapters 11-13 are added. Study materials stay pending for staff review.

DO $$
DECLARE
  v_uploader uuid;
  v_item jsonb;
  v_items jsonb := $items$[
    {"n":1,"ch":"Chapter 1 – Exploring the Investigative World of Science","topic":"Science grows through focused questions, careful observations, fair investigations, and explanations that can be checked. Plan what to change, what to measure, and what to keep the same. Record results clearly, look for patterns, and revise an explanation when evidence does not support it.","q":"What makes an investigation fair?","opts":["Changing one factor while keeping other relevant conditions the same","Changing many factors without recording them","Choosing only results that match a guess"],"a":0,"why":"A fair test helps connect an observed result to the factor being investigated."},
    {"n":2,"ch":"Chapter 2 – The Invisible Living World: Beyond Our Naked Eye","topic":"Microscopes and magnifying tools help reveal structures too small to see clearly with unaided eyes. A useful observation includes scale, focus, lighting, and a labelled drawing. Compare samples systematically and distinguish what is visible from what you infer about its function or identity.","q":"Why should a scientific drawing include labels and scale when possible?","opts":["They make observations clearer and easier to compare.","They replace the need to observe a specimen.","They prove every specimen is identical."],"a":0,"why":"Labels and scale communicate what was observed and help another person interpret it."},
    {"n":3,"ch":"Chapter 3 – Health: The Ultimate Treasure","topic":"Health includes physical, mental, and social well-being. Balanced nutrition, sleep, movement, hygiene, safe surroundings, and supportive relationships contribute to health. Reliable information and advice from qualified health professionals are more useful than rumours. Personal health needs can differ; avoid shaming or diagnosing others.","q":"Which choice supports health in a balanced way?","opts":["Regular sleep, varied food, movement, and trusted support","Skipping sleep to study every night","Using a rumour as a diagnosis"],"a":0,"why":"Health is supported by several habits and access to trustworthy guidance, not one single action."},
    {"n":4,"ch":"Chapter 4 – Electricity: Magnetic and Heating Effects","topic":"An electric current can produce heating and magnetic effects. A fuse or suitable protective device helps interrupt an unsafe current. A current-carrying coil can behave like a magnet, and changing current conditions can change the magnetic effect. Use only safe low-voltage learning equipment under supervision; never investigate household mains circuits.","q":"What is one purpose of a fuse in an electrical circuit?","opts":["To break the circuit when current becomes unsafe","To make every wire carry unlimited current","To replace the cell in a circuit"],"a":0,"why":"A fuse is designed to interrupt excessive current and help protect a circuit."},
    {"n":5,"ch":"Chapter 5 – Exploring Forces","topic":"A force is a push or pull that can change motion or shape. Balanced forces do not change an object's motion, while an unbalanced force can change its speed or direction. Friction opposes relative motion between surfaces. Use diagrams with arrows to show force direction and compare situations with controlled conditions.","q":"What can an unbalanced force do to a moving object?","opts":["Change its speed or direction","Guarantee it stops instantly","Change its mass"],"a":0,"why":"A net force can change an object's motion; it does not change the object's mass."},
    {"n":6,"ch":"Chapter 6 – Pressure, Winds, Storms, and Cyclones","topic":"Pressure describes force acting over an area. Differences in air pressure are linked to air movement; warm air can rise and cooler air can move in to replace it. Weather systems can become hazardous, so warnings and safety guidance matter. Explain a wind pattern using temperature, pressure, and movement rather than treating wind as an isolated event.","q":"What is the basic relationship used to describe pressure?","opts":["Force divided by area","Area divided by time","Mass multiplied by temperature"],"a":0,"why":"Pressure is force per unit area."},
    {"n":7,"ch":"Chapter 7 – Particulate Nature of Matter","topic":"Matter is made of particles that are too small to see directly. The particle model helps explain diffusion, changes of state, and why materials behave differently as solids, liquids, and gases. Particles are arranged and move differently in each state. A model is useful when it explains observations, but it is not a literal picture at every scale.","q":"Why does a smell spread through a room over time?","opts":["Particles move and mix through the air.","The smell has no particles.","Air particles stay fixed in one place."],"a":0,"why":"Diffusion occurs as particles move and spread among other particles."},
    {"n":8,"ch":"Chapter 8 – Nature of Matter: Elements, Compounds, and Mixtures","topic":"An element contains one kind of atom; a compound has elements chemically combined in a fixed proportion; a mixture contains substances physically combined and can often be separated by physical methods. Classification depends on composition, not appearance alone. Choose a separation method based on a property such as particle size, solubility, or boiling point.","q":"Which statement describes a compound?","opts":["Its elements are chemically combined in a fixed proportion.","Its substances are always separable with a magnet.","It contains only one kind of atom."],"a":0,"why":"A compound contains two or more elements chemically combined in a definite proportion."},
    {"n":9,"ch":"Chapter 9 – The Amazing World of Solutes, Solvents, and Solutions","topic":"A solution is a uniform mixture in which a solute is dissolved in a solvent. Solubility can depend on the substances and conditions. A solution may be dilute or concentrated; these terms compare the amount of solute with the amount of solution. Describe a mixture using observations and avoid assuming that a clear liquid is pure water.","q":"In salt water, which substance is the solute?","opts":["Salt","Water","The container"],"a":0,"why":"Salt is dissolved in water, so salt is the solute and water is the solvent."},
    {"n":10,"ch":"Chapter 10 – Light: Mirrors and Lenses","topic":"Mirrors reflect light; lenses refract it. A ray diagram traces selected rays to locate an image and describe its size, orientation, and position. Curved mirrors and lenses behave differently depending on object distance. Draw a principal axis, mark the optical element and focal point, and use the same sign convention throughout a problem.","q":"What happens when light passes from air into a transparent lens?","opts":["It can change direction due to refraction.","It always disappears.","It changes into sound."],"a":0,"why":"A lens refracts light as it passes between materials with different optical properties."},
    {"n":11,"ch":"Chapter 11 – Keeping Time with the Skies","topic":"People can measure time by observing repeating patterns in the sky, such as day-night cycles and lunar phases. Earth’s rotation is linked to the daily cycle, while the Moon’s changing position relative to Earth and the Sun explains its phases. Observations over many days help distinguish a repeating pattern from a one-night change.","q":"Which motion is most directly connected to the daily cycle of day and night?","opts":["Earth rotating on its axis","The Moon changing its shape","The Sun orbiting Earth each day"],"a":0,"why":"Earth's rotation causes different places to face toward or away from the Sun during a day."},
    {"n":12,"ch":"Chapter 12 – How Nature Works in Harmony","topic":"Living things interact with one another and with non-living parts of their surroundings. Food relationships show how energy moves between organisms, while materials cycle through ecosystems. A change in one part can affect others. Use examples to identify producers, consumers, decomposers, and environmental factors, and explain links rather than memorising isolated labels.","q":"What is a producer in a food relationship?","opts":["An organism that makes its own food, usually using light","An organism that only breaks down dead matter","An organism that cannot obtain energy"],"a":0,"why":"Producers, such as green plants, make food that supports other organisms in the ecosystem."},
    {"n":13,"ch":"Chapter 13 – Our Home: Earth, a Unique Life Sustaining Planet","topic":"Earth supports life through interacting conditions such as liquid water, an atmosphere, suitable temperatures, and energy from the Sun. The atmosphere and other Earth systems influence climate and living conditions. Compare Earth with other places using evidence, and distinguish a feature that supports life from a claim that requires further investigation.","q":"Which combination is important for sustaining many forms of life on Earth?","opts":["Liquid water, suitable conditions, and available energy","No atmosphere and no energy","Only a solid surface"],"a":0,"why":"Life depends on interacting conditions; liquid water and energy are among the important factors."}
  ]$items$::jsonb;
BEGIN
  SELECT id INTO v_uploader FROM public.profiles WHERE role = 'admin' ORDER BY created_at ASC LIMIT 1;
  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin profile found; skipping Grade 8 Science refresh.';
    RETURN;
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    UPDATE public.ncert_books
    SET book_name = 'Curiosity – Grade 8', chapter_title = v_item->>'ch',
        file_url = 'https://ncert.nic.in/textbook/pdf/hecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf'
    WHERE class_number = '8' AND subject = 'Science'
      AND chapter_number = (v_item->>'n')::integer;

    IF NOT EXISTS (SELECT 1 FROM public.ncert_books WHERE class_number = '8' AND subject = 'Science'
      AND book_name = 'Curiosity – Grade 8' AND chapter_number = (v_item->>'n')::integer) THEN
      INSERT INTO public.ncert_books (class_number, subject, book_name, chapter_title, chapter_number, file_url)
      VALUES ('8', 'Science', 'Curiosity – Grade 8', v_item->>'ch', (v_item->>'n')::integer,
        'https://ncert.nic.in/textbook/pdf/hecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.study_materials m WHERE m.student_class = '8'
      AND m.subject = 'Science' AND m.chapter_title = v_item->>'ch' AND m.resource_type = 'chapter_lesson'
      AND m.academic_session = '2026-27'
      AND m.title = 'Grade 8 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Lesson') THEN
      INSERT INTO public.study_materials (title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content, file_url, file_type, uploaded_by, review_status)
      VALUES ('Grade 8 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Lesson',
        'Original chapter lesson based on the NCERT Curiosity Grade 8 textbook, 2026-27 reprint.',
        'Science', '8', v_item->>'ch', 'chapter_lesson', '2026-27',
        'NCERT Curiosity – Grade 8 (Reprint 2026-27)',
        'https://ncert.nic.in/textbook/pdf/hecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf',
        '# ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || E'\n\n## Key ideas\n' || (v_item->>'topic') || E'\n\n## Check your understanding\n' || (v_item->>'q'),
        'internal://markdown', 'text/markdown', v_uploader, 'pending');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.study_materials m WHERE m.student_class = '8'
      AND m.subject = 'Science' AND m.chapter_title = v_item->>'ch' AND m.resource_type = 'chapter_practice'
      AND m.academic_session = '2026-27'
      AND m.title = 'Grade 8 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Original Practice') THEN
      INSERT INTO public.study_materials (title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content, file_url, file_type, uploaded_by, review_status)
      VALUES ('Grade 8 Science: ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Original Practice',
        'Original DLMS question, not an official or previous-year question.', 'Science', '8', v_item->>'ch',
        'chapter_practice', '2026-27', 'Original DLMS content; chapter reference: NCERT Curiosity Grade 8',
        'https://ncert.nic.in/textbook/pdf/hecu1' || lpad((v_item->>'n'), 2, '0') || '.pdf',
        jsonb_build_object('instructions', 'Choose one answer. This is an original DLMS practice question, not a textbook or board question.',
          'questions', jsonb_build_array(jsonb_build_object('prompt', v_item->>'q',
            'options', jsonb_build_array(v_item->'opts'->>0, v_item->'opts'->>1, v_item->'opts'->>2),
            'correct_index', (v_item->>'a')::integer, 'explanation', v_item->>'why')))::text,
        'internal://markdown', 'application/json', v_uploader, 'pending');
    END IF;
  END LOOP;
END;
$$;
