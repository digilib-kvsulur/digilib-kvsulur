-- Refresh current NCERT catalogs and seed original Class 9 Science and Class 6
-- Mathematics lesson/practice resources for academic session 2026-27.
-- All created study materials remain pending for teacher review.

-- Replace only these two chapter catalogs; this tenant schema does not have
-- the newer composite unique constraint, so use a scoped delete before insert.
DELETE FROM public.ncert_books
WHERE (class_number = '9' AND subject = 'Science')
   OR (class_number = '6' AND subject = 'Mathematics');

INSERT INTO public.ncert_books
  (class_number, subject, book_name, chapter_title, chapter_number, file_url)
VALUES
  ('9','Science','Exploration – Class 9','Chapter 1 – Exploration: Entering the World of Secondary Science',1,'https://ncert.nic.in/textbook/pdf/iesc101.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 2 – Cell: The Building Block of Life',2,'https://ncert.nic.in/textbook/pdf/iesc102.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 3 – Tissues in Action',3,'https://ncert.nic.in/textbook/pdf/iesc103.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 4 – Describing Motion Around Us',4,'https://ncert.nic.in/textbook/pdf/iesc104.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 5 – Exploring Mixtures and their Separation',5,'https://ncert.nic.in/textbook/pdf/iesc105.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 6 – How Forces Affect Motion',6,'https://ncert.nic.in/textbook/pdf/iesc106.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 7 – Work, Energy, and Simple Machines',7,'https://ncert.nic.in/textbook/pdf/iesc107.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 8 – Journey Inside the Atom',8,'https://ncert.nic.in/textbook/pdf/iesc108.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 9 – Atomic Foundations of Matter',9,'https://ncert.nic.in/textbook/pdf/iesc109.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 10 – Sound Waves: Characteristics and Applications',10,'https://ncert.nic.in/textbook/pdf/iesc110.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 11 – Reproduction: How Life Continues',11,'https://ncert.nic.in/textbook/pdf/iesc111.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 12 – Patterns in Life: Diversity and Classification',12,'https://ncert.nic.in/textbook/pdf/iesc112.pdf'),
  ('9','Science','Exploration – Class 9','Chapter 13 – Earth as a System: Energy, Matter, and Life',13,'https://ncert.nic.in/textbook/pdf/iesc113.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 1 – Patterns in Mathematics',1,'https://ncert.nic.in/textbook/pdf/fegp101.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 2 – Lines and Angles',2,'https://ncert.nic.in/textbook/pdf/fegp102.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 3 – Number Play',3,'https://ncert.nic.in/textbook/pdf/fegp103.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 4 – Data Handling and Presentation',4,'https://ncert.nic.in/textbook/pdf/fegp104.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 5 – Prime Time',5,'https://ncert.nic.in/textbook/pdf/fegp105.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 6 – Perimeter and Area',6,'https://ncert.nic.in/textbook/pdf/fegp106.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 7 – Fractions',7,'https://ncert.nic.in/textbook/pdf/fegp107.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 8 – Playing with Constructions',8,'https://ncert.nic.in/textbook/pdf/fegp108.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 9 – Symmetry',9,'https://ncert.nic.in/textbook/pdf/fegp109.pdf'),
  ('6','Mathematics','Ganita Prakash – Class 6','Chapter 10 – The Other Side of Zero',10,'https://ncert.nic.in/textbook/pdf/fegp110.pdf');

DO $$
DECLARE
  v_uploader uuid;
  v_ch jsonb;
  v_data jsonb := $chapters$[
    {"class":"9","subject":"Science","book":"Exploration","no":1,"name":"Exploration: Entering the World of Secondary Science","focus":"Scientific questions, observations, evidence, variables, fair tests, and clear explanations.","learn":"Turn a broad curiosity into a testable question; distinguish observation from inference; plan a fair investigation; record evidence and communicate a conclusion with limits.","example":"To test whether light affects seedling growth, keep seed type, water, soil, and container the same; vary light exposure; measure growth over equal intervals. The result supports a conclusion only for the tested conditions.","prompt":"In a fair test of how light affects seedling growth, which factor should be changed deliberately?","options":["Light exposure","Seed type, soil, and water all together","The ruler used for every measurement"],"answer":0,"why":"Change one independent factor, light exposure, while keeping other relevant conditions as consistent as possible."},
    {"class":"9","subject":"Science","book":"Exploration","no":2,"name":"Cell: The Building Block of Life","focus":"Cell theory, cell structures, specialised cells, and how cell parts support life.","learn":"Identify the cell membrane, cytoplasm, nucleus, and selected organelles; compare plant and animal cells; connect a cell structure to its function.","example":"A cell with many chloroplasts is adapted to capture light for photosynthesis. Its structure gives a clue to its role, though cells also depend on other parts and conditions.","prompt":"Which structure controls what enters and leaves a cell?","options":["Cell membrane","Nucleus","Chloroplast"],"answer":0,"why":"The cell membrane forms the boundary and regulates exchange with the surroundings."},
    {"class":"9","subject":"Science","book":"Exploration","no":3,"name":"Tissues in Action","focus":"Organisation of cells into tissues and the relationship between structure and function.","learn":"Explain why similar cells work together as tissues; distinguish major plant and animal tissue roles; trace a simple cell-to-tissue-to-organ organisation.","example":"Muscle tissue contains cells specialised to contract. Coordinated contraction can move a body part, showing how a tissue-level property supports an organ or system.","prompt":"Why can a tissue perform a role more effectively than isolated cells acting separately?","options":["Specialised similar cells coordinate their work","Every cell changes into a different organism","Tissues contain no living cells"],"answer":0,"why":"A tissue is an organised group of specialised cells whose coordinated activity supports a shared function."},
    {"class":"9","subject":"Science","book":"Exploration","no":4,"name":"Describing Motion Around Us","focus":"Position, distance, displacement, speed, velocity, and motion graphs.","learn":"Choose a reference point; distinguish distance from displacement; calculate average speed; interpret a simple distance-time graph.","example":"A student walks 30 m east and then 10 m west. Distance is 40 m; displacement is 20 m east. The two measures answer different questions.","prompt":"A runner completes one full 400 m lap and returns to the start. What is the displacement?","options":["0 m","400 m","800 m"],"answer":0,"why":"Displacement depends on the change from start to finish; both positions are the same."},
    {"class":"9","subject":"Science","book":"Exploration","no":5,"name":"Exploring Mixtures and their Separation","focus":"Mixtures, solubility, filtration, evaporation, distillation, and choosing a separation method.","learn":"Distinguish a pure substance from a mixture; select a method using a difference in physical properties; describe what a method can and cannot separate.","example":"Sand and water can be separated by filtration because sand particles are retained by the filter while water passes through. Dissolved salt would pass through too.","prompt":"Which method is best for separating insoluble sand from water?","options":["Filtration","Magnetic separation","Handpicking"],"answer":0,"why":"A filter retains the insoluble sand while the liquid passes through."},
    {"class":"9","subject":"Science","book":"Exploration","no":6,"name":"How Forces Affect Motion","focus":"Balanced and unbalanced forces, Newton’s laws, mass, and momentum.","learn":"Represent forces with direction; explain how an unbalanced force changes motion; use qualitative reasoning about inertia and action-reaction pairs.","example":"A stationary trolley begins accelerating when a forward push is greater than opposing friction. If opposing forces balance the push, its motion does not change.","prompt":"What happens to an object’s motion when the net force on it is zero?","options":["It remains at rest or continues at constant velocity","It must speed up","It must turn in a circle"],"answer":0,"why":"Zero net force means no acceleration, so the velocity stays constant (including zero)."},
    {"class":"9","subject":"Science","book":"Exploration","no":7,"name":"Work, Energy, and Simple Machines","focus":"Work as force causing displacement, energy transfer, and mechanical advantage.","learn":"Identify when a force does work; relate work to force and displacement in the force direction; describe energy changes and the trade-off in simple machines.","example":"Lifting a bag raises its gravitational potential energy. A ramp can reduce the required force by increasing the distance over which the force acts.","prompt":"When does a force do mechanical work on an object?","options":["When it causes displacement with a component along the force","Whenever a person feels tired","Only when the object is circular"],"answer":0,"why":"Mechanical work requires displacement in the direction of a force component."},
    {"class":"9","subject":"Science","book":"Exploration","no":8,"name":"Journey Inside the Atom","focus":"Subatomic particles, atomic number, mass number, and models of atomic structure.","learn":"State the charges and relative locations of protons, neutrons, and electrons; use atomic number to identify proton count; interpret a simple atomic model.","example":"A neutral atom with atomic number 8 has 8 protons and 8 electrons. If its mass number is 16, it has 8 neutrons because 16 − 8 = 8.","prompt":"A neutral atom has atomic number 11. How many electrons does it have?","options":["11","22","0"],"answer":0,"why":"A neutral atom has equal numbers of negatively charged electrons and positively charged protons; atomic number gives the proton count."},
    {"class":"9","subject":"Science","book":"Exploration","no":9,"name":"Atomic Foundations of Matter","focus":"Valence electrons, ions, chemical bonds, and how atoms form compounds.","learn":"Use outer-shell electrons to explain simple ion formation; distinguish electron transfer from sharing; connect ions and formulae in familiar compounds.","example":"A sodium atom can lose one electron to form Na⁺, while chlorine can gain one to form Cl⁻. Opposite charges attract, giving the ionic compound sodium chloride.","prompt":"What charge does an atom have after it gains one electron?","options":["One negative charge","One positive charge","No charge change"],"answer":0,"why":"An added electron increases the negative charge by one relative to the number of protons."},
    {"class":"9","subject":"Science","book":"Exploration","no":10,"name":"Sound Waves: Characteristics and Applications","focus":"Vibrations, propagation through a medium, frequency, amplitude, and echo.","learn":"Explain sound as a vibration transmitted through a medium; relate frequency to pitch and amplitude to loudness; describe a practical use of reflection of sound.","example":"A higher-frequency vibration is heard as a higher pitch. A larger amplitude generally produces a louder sound, while the medium carries the vibration from source to listener.","prompt":"Which wave property is most directly associated with the pitch of a sound?","options":["Frequency","Amplitude","Distance travelled"],"answer":0,"why":"Pitch rises as the frequency of sound vibration increases."},
    {"class":"9","subject":"Science","book":"Exploration","no":11,"name":"Reproduction: How Life Continues","focus":"Reproductive strategies, continuity of life, and responsible scientific understanding.","learn":"Describe reproduction as a process that produces new individuals; compare basic asexual and sexual patterns; explain why reproduction supports continuity of a species.","example":"In a simple asexual process, one parent can produce offspring without fusion of gametes. Sexual reproduction involves gametes and can create variation among offspring.","prompt":"Which feature is characteristic of sexual reproduction?","options":["Fusion of gametes","Always exactly one parent and no gametes","Offspring are guaranteed identical in every trait"],"answer":0,"why":"Sexual reproduction involves the fusion of gametes and commonly produces variation."},
    {"class":"9","subject":"Science","book":"Exploration","no":12,"name":"Patterns in Life: Diversity and Classification","focus":"Observable similarities, classification, biodiversity, and evidence-based grouping.","learn":"Group organisms using shared characteristics; explain why a consistent classification system helps communication; distinguish a useful grouping feature from an arbitrary one.","example":"Grouping local plants by whether they produce seeds is based on a biological feature. A clear criterion lets different observers compare and discuss their classification.","prompt":"Why do scientists classify organisms using shared characteristics?","options":["To organise diversity and communicate relationships","To claim all organisms are identical","To remove the need for observation"],"answer":0,"why":"Classification organises the diversity of life and gives people a consistent way to discuss groups."},
    {"class":"9","subject":"Science","book":"Exploration","no":13,"name":"Earth as a System: Energy, Matter, and Life","focus":"Interactions among air, water, land, living things, and flows of energy and matter.","learn":"Describe connections among Earth’s systems; distinguish a flow of energy from cycling of matter; use an example to explain how a change can affect more than one sphere.","example":"Plants take in water and carbon dioxide and use sunlight to build biomass. Matter moves through organisms and surroundings while energy flows through the system and is eventually dispersed as heat.","prompt":"Which statement best distinguishes energy flow from matter cycling in Earth systems?","options":["Energy flows through and disperses; matter can cycle among components","Matter disappears after organisms use it","Energy and matter are always the same thing"],"answer":0,"why":"Matter is transferred and recycled among system components, whereas energy moves through and is ultimately dispersed."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":1,"name":"Patterns in Mathematics","focus":"Growing patterns, rules, visual structure, and explaining how a pattern continues.","learn":"Describe a pattern precisely; identify a repeat or growth rule; use the rule to predict later terms and explain the reasoning.","example":"In 4, 7, 10, 13, each term increases by 3. The next term is 16; the rule is more informative than listing terms alone.","prompt":"A sequence is 5, 9, 13, 17. What is the next term?","options":["21","20","22"],"answer":0,"why":"Each term increases by 4, so 17 + 4 = 21."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":2,"name":"Lines and Angles","focus":"Points, line segments, rays, intersecting and parallel lines, and angle measurement.","learn":"Name and draw basic geometric objects; identify parallel and intersecting lines; classify and measure angles using degrees.","example":"An angle of 90° is a right angle. Two lines that meet at a right angle are perpendicular.","prompt":"What type of angle measures 90°?","options":["Right angle","Acute angle","Reflex angle"],"answer":0,"why":"A right angle measures exactly 90 degrees."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":3,"name":"Number Play","focus":"Number properties, place value, divisibility, and flexible calculation strategies.","learn":"Use place value and properties of operations; test simple divisibility; explain a calculation strategy and check whether a result is reasonable.","example":"For 48 + 27, regroup 48 + 2 + 25 = 50 + 25 = 75. Compensation can make mental calculation easier while preserving the total.","prompt":"Which number is divisible by 3?","options":["42","41","52"],"answer":0,"why":"The digit sum of 42 is 6, which is divisible by 3; the other digit sums are not."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":4,"name":"Data Handling and Presentation","focus":"Collecting, organising, representing, and interpreting data with tables and graphs.","learn":"Sort data into a frequency table; choose a suitable representation; read a graph and support a comparison with the displayed values.","example":"If a pictograph uses one symbol for 2 books, 5 symbols represent 10 books. Always check the key before comparing categories.","prompt":"A graph key says one symbol represents 5 students. What do 4 symbols represent?","options":["20 students","9 students","45 students"],"answer":0,"why":"Four symbols represent 4 × 5 = 20 students."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":5,"name":"Prime Time","focus":"Factors, multiples, prime and composite numbers, and common factors or multiples.","learn":"Find factor pairs; distinguish prime from composite numbers; use common factors and multiples to solve simple grouping and repetition problems.","example":"The factors of 18 are 1, 2, 3, 6, 9, and 18. Since it has more than two factors, 18 is composite.","prompt":"Which number is prime?","options":["13","15","21"],"answer":0,"why":"13 has exactly two positive factors, 1 and 13; 15 and 21 have additional factors."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":6,"name":"Perimeter and Area","focus":"Measuring boundary length and surface coverage with standard units.","learn":"Calculate perimeter by adding side lengths; find rectangle area using length × breadth; label units and distinguish linear from square units.","example":"A rectangle 8 cm long and 3 cm wide has perimeter 2(8 + 3) = 22 cm and area 8 × 3 = 24 cm².","prompt":"What is the area of a rectangle 7 cm by 4 cm?","options":["28 cm²","22 cm","11 cm²"],"answer":0,"why":"Area = length × breadth = 7 × 4 = 28 square centimetres."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":7,"name":"Fractions","focus":"Equal parts, equivalent fractions, comparison, and addition or subtraction in simple cases.","learn":"Represent a fraction as equal parts of a whole; find equivalent fractions; compare fractions with related denominators; add or subtract like fractions.","example":"Three-fourths and six-eighths are equivalent because multiplying numerator and denominator of 3/4 by 2 gives 6/8.","prompt":"Which fraction is equivalent to 2/3?","options":["4/6","3/5","2/6"],"answer":0,"why":"Multiplying numerator and denominator by 2 gives 4/6, preserving the fraction’s value."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":8,"name":"Playing with Constructions","focus":"Using ruler and compass carefully to construct geometric figures.","learn":"Use a ruler to draw and measure segments; use a compass to transfer a length; follow construction steps and check the completed figure.","example":"To copy a segment AB, open the compass to the distance AB, draw a ray from a new point P, and mark the same distance on the ray.","prompt":"What does a compass transfer when copying a line segment?","options":["The segment’s length","The segment’s colour","The paper’s thickness"],"answer":0,"why":"The compass opening preserves and transfers the distance between the segment’s endpoints."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":9,"name":"Symmetry","focus":"Line symmetry, reflection, and identifying matching halves of figures.","learn":"Identify a line of symmetry; test whether a fold maps one half onto the other; distinguish visual balance from exact reflection symmetry.","example":"A square has four lines of symmetry: two through opposite side midpoints and two through opposite vertices.","prompt":"How many lines of symmetry does a non-square rectangle have?","options":["2","1","4"],"answer":0,"why":"A non-square rectangle has one horizontal and one vertical line through its centre."},
    {"class":"6","subject":"Mathematics","book":"Ganita Prakash","no":10,"name":"The Other Side of Zero","focus":"Integers, negative numbers, ordering, and movement on a number line.","learn":"Locate positive and negative integers; compare their positions; model addition or subtraction as movement on a number line.","example":"Starting at −2 and moving 5 units to the right ends at 3. Rightward movement increases the number.","prompt":"Which integer is greater: −3 or −7?","options":["−3","−7","They are equal"],"answer":0,"why":"On a number line, −3 lies to the right of −7, so −3 is greater."}
  ]$chapters$::jsonb;
BEGIN
  SELECT id INTO v_uploader FROM public.profiles
  WHERE role = 'admin' ORDER BY created_at ASC LIMIT 1;

  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin profile found; skipping Class 9 Science and Class 6 Mathematics resources.';
    RETURN;
  END IF;

  FOR v_ch IN SELECT * FROM jsonb_array_elements(v_data) LOOP
    INSERT INTO public.study_materials (
      title, description, subject, student_class, chapter_title, resource_type,
      academic_session, source_label, source_url, markdown_content,
      file_url, file_type, uploaded_by, review_status
    )
    SELECT
      format('Class %s %s: %s — Chapter Lesson', v_ch->>'class', v_ch->>'subject', v_ch->>'name'),
      v_ch->>'focus', v_ch->>'subject', v_ch->>'class',
      format('Chapter %s – %s', v_ch->>'no', v_ch->>'name'),
      'chapter_lesson', '2026-27',
      format('NCERT %s, Reprint/Edition 2026-27; CBSE Curriculum 2026-27', v_ch->>'book'),
      CASE WHEN v_ch->>'class' = '9'
        THEN format('https://ncert.nic.in/textbook/pdf/iesc1%s.pdf', lpad(v_ch->>'no',2,'0'))
        ELSE format('https://ncert.nic.in/textbook/pdf/fegp1%s.pdf', lpad(v_ch->>'no',2,'0')) END,
      format('# %s — Chapter Lesson' || E'\n\n## Chapter focus\n%s\n\n## Learning goals\n%s\n\n## Worked example\n%s\n\n## Recall check\nExplain the main idea in your own words, then solve one unfamiliar example and show each step.', v_ch->>'name',v_ch->>'focus',v_ch->>'learn',v_ch->>'example'),
      'internal://markdown', 'text/markdown', v_uploader, 'pending'
    WHERE NOT EXISTS (
      SELECT 1 FROM public.study_materials m
      WHERE m.student_class = v_ch->>'class' AND m.subject = v_ch->>'subject'
        AND m.chapter_title = format('Chapter %s – %s', v_ch->>'no', v_ch->>'name')
        AND m.resource_type = 'chapter_lesson' AND m.academic_session = '2026-27'
        AND m.title = format('Class %s %s: %s — Chapter Lesson', v_ch->>'class', v_ch->>'subject', v_ch->>'name')
    );

    INSERT INTO public.study_materials (
      title, description, subject, student_class, chapter_title, resource_type,
      academic_session, source_label, source_url, markdown_content,
      file_url, file_type, uploaded_by, review_status
    )
    SELECT
      format('Class %s %s: %s — Original Practice', v_ch->>'class', v_ch->>'subject', v_ch->>'name'),
      'Original DLMS practice question aligned to the chapter; teacher review draft.',
      v_ch->>'subject', v_ch->>'class',
      format('Chapter %s – %s', v_ch->>'no', v_ch->>'name'),
      'chapter_practice', '2026-27',
      format('NCERT %s, Reprint/Edition 2026-27; CBSE Curriculum 2026-27', v_ch->>'book'),
      CASE WHEN v_ch->>'class' = '9'
        THEN format('https://ncert.nic.in/textbook/pdf/iesc1%s.pdf', lpad(v_ch->>'no',2,'0'))
        ELSE format('https://ncert.nic.in/textbook/pdf/fegp1%s.pdf', lpad(v_ch->>'no',2,'0')) END,
      jsonb_build_object('instructions','Choose one answer. This is an original DLMS practice question, not a board question.','questions',jsonb_build_array(jsonb_build_object('prompt',v_ch->>'prompt','options',jsonb_build_array(v_ch->'options'->>0,v_ch->'options'->>1,v_ch->'options'->>2),'correct_index',(v_ch->>'answer')::integer,'explanation',v_ch->>'why')))::text,
      'internal://markdown', 'application/json', v_uploader, 'pending'
    WHERE NOT EXISTS (
      SELECT 1 FROM public.study_materials m
      WHERE m.student_class = v_ch->>'class' AND m.subject = v_ch->>'subject'
        AND m.chapter_title = format('Chapter %s – %s', v_ch->>'no', v_ch->>'name')
        AND m.resource_type = 'chapter_practice' AND m.academic_session = '2026-27'
        AND m.title = format('Class %s %s: %s — Original Practice', v_ch->>'class', v_ch->>'subject', v_ch->>'name')
    );
  END LOOP;
END;
$$;
