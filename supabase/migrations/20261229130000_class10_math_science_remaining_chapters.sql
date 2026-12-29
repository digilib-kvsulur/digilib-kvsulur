-- Continue the Class 10 Mathematics and Science teacher-review batch.
-- Chapter names and links follow NCERT Class X books reprinted for 2026-27.
-- All content is original and remains pending staff review.

DO $$
DECLARE
  v_uploader uuid;
  v_item jsonb;
  v_items jsonb := $items$[
    {"s":"Mathematics","ch":"Chapter 4 – Quadratic Equations","u":"jemh104","lesson":"A quadratic equation has the form ax² + bx + c = 0, with a ≠ 0. Solve by factorisation when the expression factors neatly, or use x = (−b ± √(b² − 4ac))/(2a). The discriminant D = b² − 4ac tells the nature of real roots: D > 0 gives two distinct real roots, D = 0 gives equal real roots, and D < 0 gives no real roots. Check a solution by substitution.","q":"For 2x² − 5x + 2 = 0, what are the roots?","opts":["2 and 1/2","−2 and −1/2","2 and −1/2"],"ans":0,"why":"Factor: (2x − 1)(x − 2) = 0, so x = 1/2 or x = 2."},
    {"s":"Mathematics","ch":"Chapter 5 – Arithmetic Progressions","u":"jemh105","lesson":"An arithmetic progression (AP) has a constant difference d between consecutive terms. If the first term is a, the nth term is aₙ = a + (n − 1)d. The sum of the first n terms is Sₙ = n/2[2a + (n − 1)d], equivalently n/2(a + l) when l is the last term. Identify a, d, and n before substituting, and keep the sign of d consistent.","q":"An AP begins 4, 7, 10, … . What is its 12th term?","opts":["37","40","34"],"ans":0,"why":"a = 4 and d = 3, so a₁₂ = 4 + 11×3 = 37."},
    {"s":"Mathematics","ch":"Chapter 6 – Triangles","u":"jemh106","lesson":"Similar triangles have equal corresponding angles and proportional corresponding sides. The Basic Proportionality Theorem says a line parallel to one side of a triangle divides the other two sides in the same ratio; its converse can establish parallelism. When proving similarity, name the matching vertices in order, then use the correct side ratios. Similarity is different from congruence: similar shapes may have different sizes.","q":"If ΔABC ~ ΔDEF and AB/DE = 3/2, what is the scale factor from ΔDEF to ΔABC?","opts":["3/2","2/3","1/2"],"ans":0,"why":"The corresponding side ratio AB/DE is 3/2, so lengths in ABC are 3/2 times the matching lengths in DEF."},
    {"s":"Mathematics","ch":"Chapter 7 – Coordinate Geometry","u":"jemh107","lesson":"The distance between P(x₁,y₁) and Q(x₂,y₂) is √[(x₂−x₁)² + (y₂−y₁)²]. A point dividing PQ internally in the ratio m:n has coordinates ((mx₂+nx₁)/(m+n), (my₂+ny₁)/(m+n)). Label which endpoint receives each weight before using the section formula. Coordinates and lengths should be checked against a sketch when possible.","q":"What is the distance between (1, 2) and (4, 6)?","opts":["5","7","√13"],"ans":0,"why":"Distance = √[(4−1)²+(6−2)²] = √(9+16) = 5."},
    {"s":"Mathematics","ch":"Chapter 8 – Introduction to Trigonometry","u":"jemh108","lesson":"For an acute angle θ in a right triangle, sin θ = opposite/hypotenuse, cos θ = adjacent/hypotenuse, and tan θ = opposite/adjacent. The reciprocal ratios are cosec, sec, and cot. Learn the standard-angle values for 30°, 45°, and 60° and use sin²θ + cos²θ = 1 to check identities. State the angle and keep side labels relative to that angle.","q":"In a right triangle, the side opposite θ is 3 and the hypotenuse is 5. What is sin θ?","opts":["3/5","4/5","5/3"],"ans":0,"why":"Sine is opposite divided by hypotenuse, so sin θ = 3/5."},
    {"s":"Mathematics","ch":"Chapter 9 – Some Applications of Trigonometry","u":"jemh109","lesson":"Heights-and-distances problems model a horizontal line of sight and a right triangle. The angle of elevation is measured upward from the horizontal; the angle of depression is measured downward. Draw and label the triangle, identify the known side relative to the given angle, and choose a ratio such as tan θ = height/distance. For this syllabus, use simple setups with the specified standard angles.","q":"A point is 10 m from a tower. The angle of elevation to its top is 45°. Ignoring eye height, what is the tower height?","opts":["10 m","5 m","10√2 m"],"ans":0,"why":"tan 45° = height/10 = 1, so the height is 10 m."},
    {"s":"Mathematics","ch":"Chapter 10 – Circles","u":"jemh110","lesson":"A tangent touches a circle at exactly one point. The radius to the point of contact is perpendicular to the tangent. Tangents drawn from the same external point have equal lengths. To solve a proof or length problem, mark the point of contact, draw the radius, and identify the right triangles or equal tangent segments before calculating.","q":"A tangent touches a circle at T, whose centre is O. What is the angle between OT and the tangent at T?","opts":["90°","45°","180°"],"ans":0,"why":"The tangent at any point is perpendicular to the radius through that point."},
    {"s":"Mathematics","ch":"Chapter 11 – Areas Related to Circles","u":"jemh111","lesson":"For radius r, a sector with central angle θ has area (θ/360°)πr² and arc length (θ/360°)2πr. A segment's area is the sector area minus the area of its triangle. Keep units squared for area and linear for arc length. In a composite figure, separate the shapes and add or subtract only the required regions.","q":"What is the area of a 90° sector in a circle of radius 4 cm?","opts":["4π cm²","8π cm²","16π cm²"],"ans":0,"why":"(90/360)π(4²) = 4π cm²."},
    {"s":"Mathematics","ch":"Chapter 12 – Surface Areas and Volumes","u":"jemh112","lesson":"For combined solids, calculate only the exposed surfaces and the volume of each component. Useful formulae include cylinder volume πr²h, cone volume (1/3)πr²h, and sphere volume (4/3)πr³. When solids are joined, a shared internal face is not part of the outside surface. Convert all dimensions to the same unit before calculating.","q":"A cylinder has radius 3 cm and height 5 cm. What is its volume?","opts":["45π cm³","15π cm³","30π cm³"],"ans":0,"why":"V = πr²h = π×9×5 = 45π cm³."},
    {"s":"Mathematics","ch":"Chapter 13 – Statistics","u":"jemh113","lesson":"For grouped data, the mean can be found using Σfᵢxᵢ/Σfᵢ, where xᵢ is a class mark. The median uses the median class and cumulative frequency; the mode uses the modal class and neighboring frequencies. Keep class intervals ordered and distinguish frequency f from cumulative frequency. Check whether the question asks for mean, median, or mode before selecting a method.","q":"For class interval 10–20, what is the class mark?","opts":["15","10","20"],"ans":0,"why":"Class mark is the midpoint: (10+20)/2 = 15."},
    {"s":"Mathematics","ch":"Chapter 14 – Probability","u":"jemh114","lesson":"For equally likely outcomes, P(E) = (number of outcomes favourable to E)/(total number of outcomes). A probability is between 0 and 1, inclusive. The probability of the complement is 1 − P(E). List the sample space carefully and make sure outcomes are equally likely before using the classical definition.","q":"A fair die is rolled. What is the probability of getting an even number?","opts":["1/2","1/3","2/3"],"ans":0,"why":"The favourable outcomes are 2, 4, and 6: 3 out of 6, which is 1/2."},
    {"s":"Science","ch":"Chapter 4 – Carbon and its Compounds","u":"jesc104","lesson":"Carbon forms covalent bonds and can make chains, branches, and rings. A homologous series has a shared functional group and general pattern, with neighboring members differing by –CH₂–. Learn basic naming from the longest chain and functional group. Combustion, oxidation, addition, and substitution are distinct reaction patterns; write reactants and products carefully and balance equations.","q":"What is the difference between two consecutive members of a homologous series?","opts":["–CH₂–","–OH","–COOH"],"ans":0,"why":"Successive members of a homologous series differ by one –CH₂– unit."},
    {"s":"Science","ch":"Chapter 5 – Life Processes","u":"jesc105","lesson":"Life processes maintain an organism: nutrition obtains materials, respiration releases usable energy, transport moves substances, and excretion removes wastes. In plants, photosynthesis uses light energy to make glucose from carbon dioxide and water, releasing oxygen. In humans, connect each organ to its role in a system rather than memorising organs as an unconnected list.","q":"Which process releases usable energy from food inside cells?","opts":["Respiration","Transpiration","Excretion"],"ans":0,"why":"Cellular respiration breaks down food molecules and releases energy for cell activities."},
    {"s":"Science","ch":"Chapter 6 – Control and Coordination","u":"jesc106","lesson":"The nervous system detects stimuli, processes information, and coordinates rapid responses. A reflex arc gives a quick, automatic response through a pathway involving a receptor, sensory neuron, relay, motor neuron, and effector. Hormones provide chemical coordination and often act more slowly. In plants, growth responses can depend on direction of a stimulus and hormone action.","q":"Which pathway describes a simple reflex response?","opts":["Receptor → sensory neuron → CNS/relay → motor neuron → effector","Effector → motor neuron → receptor → sensory neuron","Hormone → receptor → sensory neuron only"],"ans":0,"why":"A reflex arc carries information from receptor through a neural pathway to the responding effector."},
    {"s":"Science","ch":"Chapter 7 – How do Organisms Reproduce","u":"jesc107","lesson":"Reproduction produces new individuals. Asexual reproduction involves one parent and no fusion of gametes; sexual reproduction involves gametes and creates genetic variation. In flowering plants, pollen carries male gametes and fertilisation occurs after pollination. Human reproductive health includes responsible care, hygiene, and accurate understanding of reproductive systems.","q":"Which feature is characteristic of sexual reproduction?","opts":["Fusion of gametes","Only one parent and no gametes","Offspring always genetically identical to the parent"],"ans":0,"why":"Sexual reproduction involves the fusion of gametes and generally creates variation."},
    {"s":"Science","ch":"Chapter 8 – Heredity","u":"jesc108","lesson":"Heredity describes how traits pass between generations. Genes are units of inheritance carried on chromosomes. A trait can be influenced by inherited information and, in some cases, the environment. The CBSE 2026-27 Class X Science curriculum identifies Heredity and Evolution as not assessed in the year-end examination; use this lesson for formative learning or portfolio work, not board-exam prediction.","q":"Where are genes located in cells?","opts":["On chromosomes","In the cell wall only","Only in the cytoplasm outside genetic material"],"ans":0,"why":"Genes are segments of DNA carried on chromosomes. This item is formative, consistent with CBSE's 2026-27 guidance."},
    {"s":"Science","ch":"Chapter 9 – Light – Reflection and Refraction","u":"jesc109","lesson":"Reflection changes a light ray's direction at a surface; refraction changes its direction when it enters a medium where its speed differs. For spherical mirrors and lenses, draw a principal-axis ray diagram and use a consistent sign convention. The mirror/lens relation and magnification connect object, image, and focal distances; include units and interpret the image description.","q":"When light enters glass from air at an oblique angle, what generally happens to its speed?","opts":["It decreases","It increases","It becomes zero"],"ans":0,"why":"Light travels more slowly in glass than in air, causing refraction at the boundary."},
    {"s":"Science","ch":"Chapter 10 – Human Eye and Colourful World","u":"jesc110","lesson":"The eye lens focuses light on the retina, and the ciliary muscles adjust its focal length for near and distant vision. Myopia is corrected with a concave lens; hypermetropia with a convex lens. Dispersion separates white light into colours, while atmospheric scattering helps explain phenomena such as the blue appearance of the sky. Connect each vision defect to the image position and correction.","q":"Which lens is commonly used to correct myopia?","opts":["Concave lens","Convex lens","Plane mirror"],"ans":0,"why":"A concave lens diverges incoming rays so a myopic eye can focus the image on the retina."},
    {"s":"Science","ch":"Chapter 11 – Electricity","u":"jesc111","lesson":"Electric current is the rate of flow of charge, I = Q/t. Ohm's law gives V = IR for a conductor under suitable constant physical conditions. In series, resistances add; in parallel, reciprocal resistances add. Electric power is P = VI, also I²R or V²/R. Track units (A, V, Ω, W) and distinguish energy from power.","q":"A 6 Ω resistor carries 2 A. What is the potential difference across it?","opts":["12 V","3 V","8 V"],"ans":0,"why":"By V = IR, V = 2×6 = 12 V."},
    {"s":"Science","ch":"Chapter 12 – Magnetic Effects of Electric Current","u":"jesc112","lesson":"A current produces a magnetic field. Field-line direction can be found with the right-hand thumb rule, and the force direction on a current-carrying conductor in a magnetic field with Fleming's left-hand rule. A solenoid behaves like a bar magnet. CBSE marks motor, electromagnetic induction, and generator as formative-only topics for 2026-27; do not treat those as year-end exam targets.","q":"What does a magnetic field pattern around a straight current-carrying wire show?","opts":["Concentric circles around the wire","Parallel lines along the wire only","No field around the wire"],"ans":0,"why":"The field lines around a straight current-carrying conductor form concentric circles."},
    {"s":"Science","ch":"Chapter 13 – Our Environment","u":"jesc113","lesson":"An ecosystem includes organisms and their physical environment interacting. Producers capture energy, consumers obtain it by feeding, and decomposers break down dead matter. Energy flows through trophic levels and is not recycled in the way matter is. Waste can be biodegradable or non-biodegradable; reducing waste and preventing harmful accumulation support environmental health.","q":"What is the main role of decomposers in an ecosystem?","opts":["Break down dead matter and return materials to the environment","Create sunlight for producers","Stop all energy transfer"],"ans":0,"why":"Decomposers break down dead organisms and wastes, helping recycle materials."}
  ]$items$::jsonb;
BEGIN
  SELECT id INTO v_uploader FROM public.profiles WHERE role = 'admin' ORDER BY created_at ASC LIMIT 1;
  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin profile found; skipping Class 10 chapter resource seed.';
    RETURN;
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    IF NOT EXISTS (
      SELECT 1 FROM public.study_materials m
      WHERE m.student_class = '10' AND m.subject = v_item->>'s'
        AND m.chapter_title = v_item->>'ch'
        AND m.resource_type = 'chapter_lesson'
        AND m.academic_session = '2026-27'
        AND m.title = 'Class 10 ' || (v_item->>'s') || ': ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Chapter Lesson'
    ) THEN
      INSERT INTO public.study_materials (
        title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content,
        file_url, file_type, uploaded_by, review_status
      ) VALUES (
        'Class 10 ' || (v_item->>'s') || ': ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Chapter Lesson',
        'Original chapter notes aligned to CBSE and NCERT 2026-27. Teacher review draft.',
        v_item->>'s', '10', v_item->>'ch', 'chapter_lesson', '2026-27',
        'NCERT Textbook for Class X (Reprint 2026-27); CBSE Curriculum 2026-27',
        'https://ncert.nic.in/textbook/pdf/' || (v_item->>'u') || '.pdf',
        '# ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || E'\n\n## Key ideas\n' || (v_item->>'lesson') || E'\n\n## Quick check\n' || (v_item->>'q'),
        'internal://markdown', 'text/markdown', v_uploader, 'pending'
      );
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM public.study_materials m
      WHERE m.student_class = '10' AND m.subject = v_item->>'s'
        AND m.chapter_title = v_item->>'ch'
        AND m.resource_type = 'chapter_practice'
        AND m.academic_session = '2026-27'
        AND m.title = 'Class 10 ' || (v_item->>'s') || ': ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Original Practice'
    ) THEN
      INSERT INTO public.study_materials (
        title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content,
        file_url, file_type, uploaded_by, review_status
      ) VALUES (
        'Class 10 ' || (v_item->>'s') || ': ' || regexp_replace(v_item->>'ch', '^Chapter [0-9]+ – ', '') || ' — Original Practice',
        'Original DLMS practice question, not an official or previous-year question. Teacher review draft.',
        v_item->>'s', '10', v_item->>'ch', 'chapter_practice', '2026-27',
        'Original DLMS content; chapter reference: NCERT Class X 2026-27',
        'https://ncert.nic.in/textbook/pdf/' || (v_item->>'u') || '.pdf',
        jsonb_build_object(
          'instructions', 'Choose one answer. This is an original DLMS practice question, not a board question.',
          'questions', jsonb_build_array(jsonb_build_object(
            'prompt', v_item->>'q',
            'options', jsonb_build_array(v_item->'opts'->>0, v_item->'opts'->>1, v_item->'opts'->>2),
            'correct_index', (v_item->>'ans')::integer,
            'explanation', v_item->>'why'
          ))
        )::text,
        'internal://markdown', 'application/json', v_uploader, 'pending'
      );
    END IF;
  END LOOP;
END;
$$;
