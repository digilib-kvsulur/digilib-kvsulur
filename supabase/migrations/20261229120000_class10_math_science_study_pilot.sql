-- Teacher-review pilot for Class 10 Mathematics and Science (2026-27).
-- Content is original and chapter-linked. NCERT PDFs are linked, never copied.
-- Rows stay pending until a subject teacher reviews them.

DO $$
DECLARE
  v_uploader uuid;
  v_item jsonb;
  v_items jsonb := $items$[
    {
      "subject":"Mathematics","chapter":"Chapter 1 – Real Numbers","chapter_no":1,"kind":"chapter_lesson",
      "title":"Class 10 Mathematics: Real Numbers — Chapter Lesson",
      "description":"Prime factorisation, the Fundamental Theorem of Arithmetic, and irrationality proofs, aligned to the 2026-27 Class X Mathematics curriculum.",
      "source":"https://ncert.nic.in/textbook/pdf/jemh101.pdf",
      "content":"# Real Numbers — Chapter Lesson\n\n## Overview\nThis chapter uses prime factorisation to reason about integers and to prove that selected square roots are irrational.\n\n## What you should learn\n- State the Fundamental Theorem of Arithmetic and use it to compare prime factors.\n- Prove that √2, √3, and √5 are irrational using contradiction.\n- Keep a proof's assumptions and divisibility steps explicit.\n\n## Key ideas\nEvery integer greater than 1 has a prime factorisation that is unique apart from the order of its factors. For an irrationality proof, assume the square root can be written as a fraction in lowest terms. Squaring the equation and using prime divisibility forces both numerator and denominator to share a factor, contradicting that the fraction was in lowest terms.\n\n## Worked example\nShow √2 is irrational. Suppose √2 = a/b where a and b are coprime positive integers. Then a² = 2b², so a² is even and therefore a is even. Write a = 2k. Substitution gives b² = 2k², so b is even too. This contradicts that a and b are coprime.\n\n## Key terms\nPrime factorisation; coprime integers; contradiction; irrational number.\n\n## Quick recap\nMake the lowest-terms assumption first, use prime divisibility on the squared equation, and finish by stating the contradiction.\n\n## Check your understanding\nWhy is it important to assume that a/b is in lowest terms before beginning the proof?"
    },
    {
      "subject":"Mathematics","chapter":"Chapter 1 – Real Numbers","chapter_no":1,"kind":"chapter_practice",
      "title":"Class 10 Mathematics: Real Numbers — Original Practice",
      "description":"Three original questions on prime factorisation and irrationality; teacher review draft.",
      "source":"https://ncert.nic.in/textbook/pdf/jemh101.pdf",
      "content":{"instructions":"Choose one answer for each question. These are original DLMS practice questions, not board questions.","questions":[
        {"prompt":"Which statement is the key contradiction in a lowest-terms proof that √2 is irrational?","options":["Both numerator and denominator must be even.","The numerator must be larger than the denominator.","The fraction must be negative."],"correct_index":0,"explanation":"The equation forces the numerator and denominator both to be divisible by 2, contradicting that the fraction was in lowest terms."},
        {"prompt":"What does uniqueness in the Fundamental Theorem of Arithmetic mean?","options":["A composite integer has one prime factorisation apart from factor order.","Every integer has exactly two prime factors.","Prime factors must appear in increasing order."],"correct_index":0,"explanation":"The prime factors and their multiplicities are fixed; rearranging their order does not create a different factorisation."},
        {"prompt":"If a prime p divides a², what follows for an integer a?","options":["p divides a.","a divides p.","a must equal p."],"correct_index":0,"explanation":"A prime divisor of a square must divide the base. This fact supports the contradiction proof."}
      ]}
    },
    {
      "subject":"Mathematics","chapter":"Chapter 2 – Polynomials","chapter_no":2,"kind":"chapter_lesson",
      "title":"Class 10 Mathematics: Polynomials — Chapter Lesson",
      "description":"Connect polynomial zeroes to graphs and coefficients of quadratic polynomials, aligned to the 2026-27 Class X Mathematics curriculum.",
      "source":"https://ncert.nic.in/textbook/pdf/jemh102.pdf",
      "content":"# Polynomials — Chapter Lesson\n\n## Overview\nA zero of a polynomial is an input where its value is zero. For a quadratic polynomial, the zeroes are linked to its coefficients.\n\n## What you should learn\n- Find zeroes algebraically and interpret them as x-intercepts of a graph.\n- Verify the sum and product relationships for a quadratic polynomial.\n- Check results by substituting each zero into the polynomial.\n\n## Key ideas\nFor p(x) = ax² + bx + c with a ≠ 0 and zeroes α and β, α + β = −b/a and αβ = c/a. A graph meets the x-axis where y = p(x) = 0. A polynomial may have two, one repeated, or no real zeroes.\n\n## Worked example\nFor p(x) = x² − 5x + 6, factor p(x) = (x − 2)(x − 3). The zeroes are 2 and 3. Their sum is 5 = −(−5)/1, and their product is 6 = 6/1.\n\n## Key terms\nPolynomial; zero; coefficient; x-intercept; quadratic.\n\n## Quick recap\nA zero makes p(x) equal zero. For a quadratic, compare the sum and product of the zeroes with −b/a and c/a.\n\n## Check your understanding\nHow can a graph help you estimate the number of real zeroes?"
    },
    {
      "subject":"Mathematics","chapter":"Chapter 2 – Polynomials","chapter_no":2,"kind":"chapter_practice",
      "title":"Class 10 Mathematics: Polynomials — Original Practice",
      "description":"Three original questions on quadratic zeroes and coefficient relationships; teacher review draft.",
      "source":"https://ncert.nic.in/textbook/pdf/jemh102.pdf",
      "content":{"instructions":"Choose one answer for each question. These are original DLMS practice questions, not board questions.","questions":[
        {"prompt":"For x² − 7x + 10, what are the sum and product of the zeroes?","options":["7 and 10","−7 and 10","7 and −10"],"correct_index":0,"explanation":"For ax² + bx + c, the sum is −b/a = 7 and the product is c/a = 10."},
        {"prompt":"What does a real zero represent on the graph of y = p(x)?","options":["An x-coordinate where the graph meets the x-axis.","A y-coordinate where the graph meets the y-axis.","The highest point of the graph."],"correct_index":0,"explanation":"At a zero, p(x) = 0, so the corresponding point lies on the x-axis."},
        {"prompt":"A quadratic has zeroes −2 and 4. What is their product?","options":["−8","2","8"],"correct_index":0,"explanation":"Multiply the zeroes: (−2)(4) = −8. This equals c/a for the polynomial."}
      ]}
    },
    {
      "subject":"Mathematics","chapter":"Chapter 3 – Pair of Linear Equations in Two Variables","chapter_no":3,"kind":"chapter_lesson",
      "title":"Class 10 Mathematics: Pair of Linear Equations — Chapter Lesson",
      "description":"Graphical meaning, consistency, and substitution/elimination methods, aligned to the 2026-27 Class X Mathematics curriculum.",
      "source":"https://ncert.nic.in/textbook/pdf/jemh103.pdf",
      "content":"# Pair of Linear Equations in Two Variables — Chapter Lesson\n\n## Overview\nTwo linear equations describe two lines. Their common solution is the point that satisfies both equations.\n\n## What you should learn\n- Solve a pair by substitution and elimination.\n- Interpret intersecting, parallel, and coincident lines.\n- Translate a simple situation into two equations and check the solution.\n\n## Key ideas\nFor a₁x + b₁y + c₁ = 0 and a₂x + b₂y + c₂ = 0, one solution occurs when the lines intersect; no solution occurs when they are parallel; infinitely many solutions occur when they are the same line. Algebraically, compare a₁/a₂, b₁/b₂, and c₁/c₂.\n\n## Worked example\nSolve x + y = 7 and x − y = 1. Add the equations to get 2x = 8, so x = 4. Substitute into x + y = 7 to get y = 3. Check: 4 + 3 = 7 and 4 − 3 = 1.\n\n## Key terms\nLinear equation; ordered pair; consistent; inconsistent; substitution; elimination.\n\n## Quick recap\nChoose a method that removes or isolates a variable cleanly, then substitute the result into both original equations.\n\n## Check your understanding\nWhat does the intersection of two lines represent in a pair of equations?"
    },
    {
      "subject":"Mathematics","chapter":"Chapter 3 – Pair of Linear Equations in Two Variables","chapter_no":3,"kind":"chapter_practice",
      "title":"Class 10 Mathematics: Pair of Linear Equations — Original Practice",
      "description":"Three original questions on solution methods and consistency; teacher review draft.",
      "source":"https://ncert.nic.in/textbook/pdf/jemh103.pdf",
      "content":{"instructions":"Choose one answer for each question. These are original DLMS practice questions, not board questions.","questions":[
        {"prompt":"Solve x + y = 9 and x − y = 3.","options":["x = 6, y = 3","x = 3, y = 6","x = 9, y = 3"],"correct_index":0,"explanation":"Adding gives 2x = 12, so x = 6; substituting gives y = 3."},
        {"prompt":"Two distinct parallel lines represent a pair of equations with:","options":["no solution","exactly one solution","infinitely many solutions"],"correct_index":0,"explanation":"Parallel distinct lines never intersect, so there is no ordered pair satisfying both equations."},
        {"prompt":"Why should a found ordered pair be substituted into both original equations?","options":["To verify it satisfies the entire system.","To change the equations into quadratic equations.","To show the lines are parallel."],"correct_index":0,"explanation":"A solution must satisfy each equation, so checking both confirms the result."}
      ]}
    },
    {
      "subject":"Science","chapter":"Chapter 1 – Chemical Reactions and Equations","chapter_no":1,"kind":"chapter_lesson",
      "title":"Class 10 Science: Chemical Reactions — Chapter Lesson",
      "description":"Represent and classify reactions, balance equations, and connect observations to chemical change; aligned to CBSE Science 2026-27.",
      "source":"https://ncert.nic.in/textbook/pdf/jesc101.pdf",
      "content":"# Chemical Reactions and Equations — Chapter Lesson\n\n## Overview\nA chemical reaction rearranges atoms to form new substances. Equations use symbols and formulae to represent that change.\n\n## What you should learn\n- Identify signs of a reaction, such as gas formation, colour change, precipitate, or temperature change.\n- Balance equations by changing coefficients, never subscripts.\n- Recognise combination, decomposition, displacement, and double-displacement patterns.\n\n## Key ideas\nAtoms are conserved in a chemical reaction, so each element must have the same atom count on both sides. For example, 2H₂ + O₂ → 2H₂O has four hydrogen atoms and two oxygen atoms on each side. A balanced equation describes proportions, not the speed or mechanism of a reaction.\n\n## Worked example\nBalance Mg + O₂ → MgO. Put 2 before MgO to make two oxygen atoms on the right, then put 2 before Mg: 2Mg + O₂ → 2MgO.\n\n## Key terms\nReactant; product; coefficient; balanced equation; precipitate; oxidation; reduction.\n\n## Quick recap\nWrite correct formulae first, count atoms, and adjust coefficients until both sides match.\n\n## Check your understanding\nWhy is changing a formula's subscript not an acceptable way to balance an equation?"
    },
    {
      "subject":"Science","chapter":"Chapter 1 – Chemical Reactions and Equations","chapter_no":1,"kind":"chapter_practice",
      "title":"Class 10 Science: Chemical Reactions — Original Practice",
      "description":"Three original questions on equations and reaction types; teacher review draft.",
      "source":"https://ncert.nic.in/textbook/pdf/jesc101.pdf",
      "content":{"instructions":"Choose one answer for each question. These are original DLMS practice questions, not board questions.","questions":[
        {"prompt":"Which is the correctly balanced equation for hydrogen reacting with oxygen to form water?","options":["2H₂ + O₂ → 2H₂O","H₂ + O₂ → H₂O","H₂ + 2O₂ → H₂O"],"correct_index":0,"explanation":"There are four H atoms and two O atoms on each side."},
        {"prompt":"A single product forms from two reactants. Which reaction pattern is this?","options":["Combination","Decomposition","Displacement"],"correct_index":0,"explanation":"A combination reaction forms one product from two or more reactants."},
        {"prompt":"When balancing an equation, which part may be changed?","options":["Coefficients before formulae","Subscripts inside formulae","Element symbols"],"correct_index":0,"explanation":"Coefficients change the number of particles while preserving each substance's chemical formula."}
      ]}
    },
    {
      "subject":"Science","chapter":"Chapter 2 – Acids, Bases and Salts","chapter_no":2,"kind":"chapter_lesson",
      "title":"Class 10 Science: Acids, Bases and Salts — Chapter Lesson",
      "description":"Indicators, common reactions, pH, and everyday relevance, aligned to CBSE Science 2026-27.",
      "source":"https://ncert.nic.in/textbook/pdf/jesc102.pdf",
      "content":"# Acids, Bases and Salts — Chapter Lesson\n\n## Overview\nAcids and bases show characteristic reactions in water and can be distinguished with indicators. Their reactions can produce salts and water.\n\n## What you should learn\n- Use litmus and other indicators to compare acidic and basic solutions.\n- Describe reactions with metals, carbonates, and each other.\n- Interpret pH as a scale for comparing acidity and basicity, without treating it as a direct measure of concentration in every case.\n\n## Key ideas\nIn aqueous solution, acids furnish H⁺ ions and bases furnish OH⁻ ions. An acid reacting with a base is neutralisation; a typical representation is acid + base → salt + water. Acids reacting with some metals can release hydrogen gas, while acids reacting with carbonates can release carbon dioxide.\n\n## Worked example\nHydrochloric acid reacts with sodium hydroxide: HCl + NaOH → NaCl + H₂O. The products are a salt and water, so this is neutralisation.\n\n## Key terms\nIndicator; acidic; basic; neutralisation; salt; pH.\n\n## Quick recap\nUse an indicator to identify a solution, then use the reaction pattern to predict products. Follow lab safety rules; never taste chemicals.\n\n## Check your understanding\nWhat products are expected when an acid neutralises a base?"
    },
    {
      "subject":"Science","chapter":"Chapter 2 – Acids, Bases and Salts","chapter_no":2,"kind":"chapter_practice",
      "title":"Class 10 Science: Acids, Bases and Salts — Original Practice",
      "description":"Three original questions on indicators, pH, and neutralisation; teacher review draft.",
      "source":"https://ncert.nic.in/textbook/pdf/jesc102.pdf",
      "content":{"instructions":"Choose one answer for each question. These are original DLMS practice questions, not board questions.","questions":[
        {"prompt":"What colour does blue litmus typically turn in an acidic solution?","options":["Red","Blue","Green"],"correct_index":0,"explanation":"Acids turn blue litmus red."},
        {"prompt":"Which products form in the reaction HCl + NaOH → ?","options":["NaCl and H₂O","Na and ClOH","H₂ and O₂"],"correct_index":0,"explanation":"Acid-base neutralisation produces sodium chloride and water."},
        {"prompt":"Which solution is more acidic on the pH scale?","options":["A solution at pH 3","A solution at pH 8","They are equally acidic"],"correct_index":0,"explanation":"A lower pH indicates greater acidity in the usual aqueous pH scale."}
      ]}
    },
    {
      "subject":"Science","chapter":"Chapter 3 – Metals and Non-metals","chapter_no":3,"kind":"chapter_lesson",
      "title":"Class 10 Science: Metals and Non-metals — Chapter Lesson",
      "description":"Compare material properties, infer reactivity, and connect ionic compound formation with electron transfer; CBSE Science 2026-27.",
      "source":"https://ncert.nic.in/textbook/pdf/jesc103.pdf",
      "content":"# Metals and Non-metals — Chapter Lesson\n\n## Overview\nThe physical and chemical properties of metals and non-metals help explain how they react and how ionic compounds form.\n\n## What you should learn\n- Compare common physical properties while recognising exceptions.\n- Use displacement observations to compare metal reactivity.\n- Explain ionic bond formation as electron transfer and describe corrosion prevention.\n\n## Key ideas\nMany metals conduct heat and electricity and can be shaped, while many non-metals are poor conductors and brittle as solids; these are patterns, not exception-free rules. A more reactive metal can displace a less reactive metal from its salt solution. Ionic compounds form when electrons transfer and oppositely charged ions attract.\n\n## Worked example\nIf iron is placed in copper sulphate solution, iron can displace copper: Fe + CuSO₄ → FeSO₄ + Cu. A coating of copper may appear, showing a displacement reaction.\n\n## Key terms\nReactivity series; displacement; ion; ionic compound; corrosion; alloy.\n\n## Quick recap\nUse evidence from reactions to compare reactivity, and connect electron transfer to the attraction between ions.\n\n## Check your understanding\nWhy can iron displace copper from copper sulphate solution?"
    },
    {
      "subject":"Science","chapter":"Chapter 3 – Metals and Non-metals","chapter_no":3,"kind":"chapter_practice",
      "title":"Class 10 Science: Metals and Non-metals — Original Practice",
      "description":"Three original questions on displacement, ions, and corrosion; teacher review draft.",
      "source":"https://ncert.nic.in/textbook/pdf/jesc103.pdf",
      "content":{"instructions":"Choose one answer for each question. These are original DLMS practice questions, not board questions.","questions":[
        {"prompt":"A metal displaces copper from copper sulphate solution. What does this show?","options":["The metal is more reactive than copper.","Copper is more reactive than the metal.","The two metals have equal reactivity."],"correct_index":0,"explanation":"A metal can displace another metal from its salt solution when it is more reactive."},
        {"prompt":"What holds the ions together in an ionic compound?","options":["Attraction between oppositely charged ions","Repulsion between identical charges","A shared pool of neutral atoms"],"correct_index":0,"explanation":"Positive and negative ions attract each other electrostatically."},
        {"prompt":"Which action helps prevent rusting of an iron object?","options":["Applying a protective paint coating","Keeping the surface wet","Scratching away its protective layer"],"correct_index":0,"explanation":"Paint limits iron's contact with water and oxygen, which are needed for rusting."}
      ]}
    }
  ]$items$::jsonb;
BEGIN
  SELECT id INTO v_uploader
  FROM public.profiles
  WHERE role = 'admin'
  ORDER BY created_at ASC
  LIMIT 1;

  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin profile found; skipping Class 10 study pilot seed.';
    RETURN;
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    IF NOT EXISTS (
      SELECT 1 FROM public.study_materials m
      WHERE m.student_class = '10'
        AND m.subject = v_item->>'subject'
        AND m.chapter_title = v_item->>'chapter'
        AND m.resource_type = v_item->>'kind'
        AND m.academic_session = '2026-27'
        AND m.title = v_item->>'title'
    ) THEN
      INSERT INTO public.study_materials (
        title, description, subject, student_class, chapter_title, resource_type,
        academic_session, source_label, source_url, markdown_content,
        file_url, file_type, uploaded_by, review_status
      ) VALUES (
        v_item->>'title', v_item->>'description', v_item->>'subject', '10',
        v_item->>'chapter', v_item->>'kind', '2026-27',
        'NCERT Textbook for Class X (Reprint 2026-27); CBSE Curriculum 2026-27',
        v_item->>'source',
        CASE WHEN jsonb_typeof(v_item->'content') = 'object'
          THEN (v_item->'content')::text
          ELSE v_item->>'content'
        END,
        'internal://markdown',
        CASE WHEN v_item->>'kind' = 'chapter_practice' THEN 'application/json' ELSE 'text/markdown' END,
        v_uploader, 'pending'
      );
    END IF;
  END LOOP;
END;
$$;
