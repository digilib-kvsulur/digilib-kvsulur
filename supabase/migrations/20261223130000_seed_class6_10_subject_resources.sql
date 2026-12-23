-- Seed comprehensive approved study resources for Classes 6–10 across the
-- 7 canonical subjects: Mathematics, Science, Social Science, Hindi, English, Sanskrit, AI.
-- Idempotent: skips any row where (student_class, subject, title) already exists.

DO $$
DECLARE
  v_uploader uuid;
  v_now timestamptz := now();
  v_items jsonb := $json$[
    {
      "c": "6", "s": "Mathematics", "ch": "Chapter 1 – Patterns in Mathematics", "t": "formula_sheet",
      "title": "Class 6 Maths Complete Formula & Rule Sheet",
      "desc": "Essential number patterns, fractions, decimals, perimeter, area, and geometry formulas for Class 6.",
      "md": "# Class 6 Mathematics — Complete Formula Sheet\n\n## Number Patterns & Properties\n- **Even numbers:** $2, 4, 6, 8, \\dots$ ($2n$)\n- **Odd numbers:** $1, 3, 5, 7, \\dots$ ($2n-1$)\n- **Triangular numbers:** $1, 3, 6, 10, 15, \\dots$ ($\\frac{n(n+1)}{2}$)\n- **Square numbers:** $1, 4, 9, 16, 25, \\dots$ ($n^2$)\n\n## Prime & Composite\n- **Prime number:** Exactly 2 factors (1 and itself). Smallest prime = **2**.\n- **LCM × HCF** = Product of two numbers.\n\n## Fractions\n- **Addition/Subtraction (like fractions):** $\\frac{a}{c} \\pm \\frac{b}{c} = \\frac{a \\pm b}{c}$\n- **Multiplication:** $\\frac{a}{b} \\times \\frac{c}{d} = \\frac{ac}{bd}$\n\n## Perimeter & Area\n- **Square:** $P = 4s$, $A = s^2$\n- **Rectangle:** $P = 2(l + b)$, $A = l \\times b$\n- **Triangle:** $P = a + b + c$\n\n## Angles\n- Acute: $< 90^\\circ$ | Right: $= 90^\\circ$ | Obtuse: $90^\\circ$–$180^\\circ$ | Straight: $= 180^\\circ$ | Reflex: $180^\\circ$–$360^\\circ$"
    },
    {
      "c": "6", "s": "Mathematics", "ch": "General Resources", "t": "quick_revision",
      "title": "Class 6 Maths Quick Exam Revision & Tricks",
      "desc": "Fast mental math tricks, divisibility rules, and common exam mistakes to avoid.",
      "md": "# Class 6 Maths — Quick Revision\n\n## Divisibility Rules\n- **2:** Last digit is even (0, 2, 4, 6, 8)\n- **3:** Sum of digits divisible by 3\n- **4:** Last 2 digits divisible by 4\n- **5:** Ends in 0 or 5\n- **9:** Sum of digits divisible by 9\n- **10:** Ends in 0\n\n## Exam Tips\n1. Always write **units** (cm, m, sq. cm) in mensuration answers.\n2. Reduce every fraction to its **lowest form**.\n3. Draw neat labeled diagrams for geometry questions."
    },
    {
      "c": "6", "s": "Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 6 Science Complete Key Concepts",
      "desc": "Chapter-wise summary of diversity in the living world, mindful eating, magnets, light, temperature, and water.",
      "md": "# Class 6 Science — Key Concepts\n\n## Living World & Nutrition\n- **Nutrients:** Carbohydrates (energy), Proteins (growth), Fats (stored energy), Vitamins & Minerals (protection).\n- **Deficiency Diseases:** Vitamin A (night blindness), B1 (beriberi), C (scurvy), D (rickets), Iron (anaemia), Iodine (goitre).\n\n## Magnets\n- Two poles: **North (N)** and **South (S)**.\n- Like poles **repel**; unlike poles **attract**.\n- Magnetic materials: Iron, Nickel, Cobalt.\n\n## Measurement & Motion\n- SI unit of length: **metre (m)**; mass: **kilogram (kg)**; time: **second (s)**; temperature: **kelvin (K)** (everyday: °C).\n\n## States of Water\n- Solid (ice) ↔ Liquid (water) ↔ Gas (vapour) via melting, freezing, evaporation, condensation."
    },
    {
      "c": "6", "s": "Science", "ch": "General Resources", "t": "pyq",
      "title": "Class 6 Science Important Questions & Answers",
      "desc": "High-yield short and long questions for periodic tests and annual exams.",
      "md": "# Class 6 Science — Important Questions\n\n1. **Why do we need roughage (dietary fibre)?** It adds bulk to food and helps prevent constipation.\n2. **Difference between transparent, translucent, and opaque objects:** Transparent lets all light pass (glass), translucent lets some pass (butter paper), opaque blocks light (wood).\n3. **Why does a freely suspended bar magnet always point North-South?** Because Earth itself behaves like a giant magnet.\n4. **What is the water cycle?** Continuous movement of water via evaporation, transpiration, condensation, and precipitation."
    },
    {
      "c": "6", "s": "Social Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 6 SST Complete Notes (Geography, History, Civics)",
      "desc": "Core concepts covering maps, continents, early Indian civilization, unity in diversity, and local governance.",
      "md": "# Class 6 Social Science (SST) — Core Notes\n\n## Geography\n- **Components of a Map:** Distance (scale), Direction (N, S, E, W), Symbols.\n- **Important Latitudes:** Equator ($0^\\circ$), Tropic of Cancer ($23.5^\\circ N$), Tropic of Capricorn ($23.5^\\circ S$).\n- **7 Continents:** Asia, Africa, North America, South America, Antarctica, Europe, Australia.\n\n## History\n- **Sources of History:** Manuscripts, inscriptions, coins, pottery, monuments.\n- **Indus-Sarasvati (Harappan) Civilization:** Planned grid cities, covered drainage, Great Bath, dockyard at Lothal.\n\n## Civics\n- **Unity in Diversity:** India's many languages, festivals, foods, and traditions united by shared values.\n- **Local Self-Government:** Gram Panchayat (rural) and Municipality / Municipal Corporation (urban)."
    },
    {
      "c": "6", "s": "Hindi", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 6 हिंदी व्याकरण और लेखन नोट्स",
      "desc": "संज्ञा, सर्वनाम, विशेषण, क्रिया, विलोम, पर्यायवाची और पत्र लेखन के सरल नोट्स।",
      "md": "# कक्षा 6 हिंदी — व्याकरण व लेखन\n\n## मुख्य व्याकरण बिंदु\n- **संज्ञा:** किसी व्यक्ति, वस्तु, स्थान या भाव के नाम को संज्ञा कहते हैं। (व्यक्तिवाचक, जातिवाचक, भाववाचक)\n- **सर्वनाम:** संज्ञा के स्थान पर प्रयुक्त शब्द — मैं, तुम, वह, यह, कौन।\n- **विशेषण:** संज्ञा या सर्वनाम की विशेषता बताने वाले शब्द — सुंदर फूल, पाँच पुस्तकें।\n- **क्रिया:** काम के करने या होने का बोध — पढ़ना, लिखना, दौड़ना।\n\n## विलोम शब्द\n- प्रकाश × अंधकार | मित्र × शत्रु | लाभ × हानि | सरल × कठिन\n\n## पत्र लेखन का प्रारूप\n1. प्रेषक का पता व दिनांक\n2. संबोधन व अभिवादन\n3. मुख्य विषय-वस्तु\n4. समापन व हस्ताक्षर"
    },
    {
      "c": "6", "s": "English", "ch": "General Resources", "t": "short_notes",
      "title": "Class 6 English Grammar & Writing Skills",
      "desc": "Parts of speech, tenses overview, informal/formal letter format, notice writing, and paragraph tips.",
      "md": "# Class 6 English — Grammar & Writing\n\n## Parts of Speech\n- **Noun:** person, place, thing, idea\n- **Pronoun:** replaces a noun (he, she, they)\n- **Verb:** action or state (run, is, read)\n- **Adjective:** describes a noun (brave, blue)\n- **Adverb:** modifies a verb (quickly, always)\n\n## Tenses Quick Guide\n- **Simple Present:** She *reads* every day.\n- **Simple Past:** She *read* yesterday.\n- **Simple Future:** She *will read* tomorrow.\n\n## Notice Writing Format\n- Boxed layout, School Name, `NOTICE`, Date, Catchy Heading, Body (What, When, Where, Who), Name & Designation."
    },
    {
      "c": "6", "s": "Sanskrit", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 6 संस्कृत व्याकरण: शब्द रूप, धातु रूप एवं संख्या",
      "desc": "बालक/लता शब्द रूप, पठ्/गम् धातु लट् लकार और 1–20 संस्कृत संख्या।",
      "md": "# कक्षा 6 संस्कृत — मुख्य व्याकरण\n\n## पठ् धातु (लट् लकार - वर्तमान काल)\n| पुरुष | एकवचन | द्विवचन | बहुवचन |\n|---|---|---|---|\n| प्रथम | पठति | पठतः | पठन्ति |\n| मध्यम | पठसि | पठथः | पठथ |\n| उत्तम | पठामि | पठावः | पठामः |\n\n## संस्कृत संख्या (1–10)\n1 एकम्, 2 द्वे, 3 त्रीणि, 4 चत्वारि, 5 पञ्च, 6 षट्, 7 सप्त, 8 अष्ट, 9 नव, 10 दश।\n\n## शब्द रूप सुझाव\n- अकारान्त पुल्लिंग: **बालकः, बालकौ, बालकाः**\n- आकारान्त स्त्रीलिंग: **लता, लते, लताः**"
    },
    {
      "c": "6", "s": "AI", "ch": "Unit 1 – Introduction to AI", "t": "short_notes",
      "title": "Class 6 AI Foundations: What is Artificial Intelligence?",
      "desc": "Beginner-friendly guide to AI in daily life, three AI domains, and smart machines.",
      "md": "# Class 6 AI — Introduction to Artificial Intelligence\n\n## What is AI?\n**Artificial Intelligence (AI)** is the ability of a computer or machine to perform tasks that normally need human intelligence — like recognizing speech, seeing objects, learning from data, and making decisions.\n\n## Three Domains of AI\n1. **Data:** Numbers, tables, weather logs, scores.\n2. **Computer Vision (CV):** Face unlock, QR scanners, photo tagging.\n3. **Natural Language Processing (NLP):** Voice assistants, translation, spell-check.\n\n## Everyday AI Examples\n- YouTube / Netflix recommendations\n- Google Maps traffic prediction\n- Email spam filter\n- Smart voice assistants"
    },
    {
      "c": "6", "s": "AI", "ch": "Unit 2 – AI Ethics & Safety", "t": "quick_revision",
      "title": "Class 6 AI Quick Revision: Ethics, Bias & Projects",
      "desc": "Responsible AI habits, privacy rules, and fun school-level AI project ideas.",
      "md": "# Class 6 AI — Ethics & Quick Revision\n\n## AI Ethics Golden Rules\n- **Privacy:** Never share passwords, address, or phone numbers with chatbots.\n- **Fairness:** AI must not be biased against any gender, region, or community.\n- **Verify:** AI can make mistakes — always double-check facts with textbooks.\n\n## Mini Project Ideas\n- Sort waste into Recyclable vs Organic using image recognition.\n- Build a simple rule-based Library FAQ chatbot."
    },

    {
      "c": "7", "s": "Mathematics", "ch": "General Resources", "t": "formula_sheet",
      "title": "Class 7 Maths Complete Formula Sheet",
      "desc": "Integers, fractions, simple equations, lines & angles, triangles, comparing quantities, perimeter & area.",
      "md": "# Class 7 Mathematics — Formula Sheet\n\n## Integers\n- $(+) \\times (+) = (+)$, $(-) \\times (-) = (+)$, $(+) \\times (-) = (-)$\n\n## Comparing Quantities\n- **Profit %** $= \\frac{\\text{Profit}}{CP} \\times 100$ | **Loss %** $= \\frac{\\text{Loss}}{CP} \\times 100$\n- **Simple Interest:** $SI = \\frac{P \\times R \\times T}{100}$\n\n## Perimeter & Area\n- **Parallelogram:** $A = b \\times h$\n- **Triangle:** $A = \\frac{1}{2} \\times b \\times h$\n- **Circle:** $C = 2\\pi r$, $A = \\pi r^2$\n\n## Exponents Laws\n- $a^m \\cdot a^n = a^{m+n}$ | $\\frac{a^m}{a^n} = a^{m-n}$ | $(a^m)^n = a^{mn}$ | $a^0 = 1$"
    },
    {
      "c": "7", "s": "Mathematics", "ch": "General Resources", "t": "pyq",
      "title": "Class 7 Maths Key Exam Questions & Tips",
      "desc": "Most repeated triangle, equation, exponent, and percentage problems for Class 7.",
      "md": "# Class 7 Maths — Important Practice\n\n1. **Angle Sum Property:** Sum of angles in any triangle is $180^\\circ$.\n2. **Exterior Angle Property:** Exterior angle equals the sum of two opposite interior angles.\n3. **Linear Equation:** Solve $3x - 5 = 16 \\Rightarrow 3x = 21 \\Rightarrow x = 7$.\n4. **Percentage:** Convert $\\frac{3}{4}$ to percent $\\Rightarrow \\frac{3}{4} \\times 100 = 75\\%$."
    },
    {
      "c": "7", "s": "Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 7 Science Complete Revision Notes",
      "desc": "Nutrition, heat, acids-bases-salts, respiration, motion & time, electric current, and light.",
      "md": "# Class 7 Science — Complete Revision\n\n## Nutrition in Plants\n- **Photosynthesis:** $\\text{CO}_2 + \\text{H}_2\\text{O} \\xrightarrow{\\text{Sunlight, Chlorophyll}} \\text{Glucose} + \\text{O}_2$\n\n## Acids, Bases & Salts\n- **Acids:** Sour, turn blue litmus **red** (HCl, citric acid).\n- **Bases:** Bitter, soapy, turn red litmus **blue** (NaOH, lime water).\n- **Neutralisation:** Acid + Base → Salt + Water + Heat.\n\n## Motion & Time\n- $\\text{Speed} = \\frac{\\text{Distance}}{\\text{Time}}$ (SI unit: m/s)\n\n## Electric Current\n- Heating effect (iron, heater, fuse) and Magnetic effect (electromagnet, electric bell)."
    },
    {
      "c": "7", "s": "Social Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 7 SST Complete Notes (History, Geography, Civics)",
      "desc": "Delhi Sultans, Mughals, Earth's interior, air & water, equality, state government, and markets.",
      "md": "# Class 7 Social Science (SST) — Core Notes\n\n## History\n- **Medieval India:** Cholas, Delhi Sultanate (Slave, Khalji, Tughlaq, Sayyid, Lodi), Mughal Empire (Babur to Aurangzeb).\n\n## Geography\n- **Layers of Earth:** Crust, Mantle, Core.\n- **Layers of Atmosphere:** Troposphere, Stratosphere, Mesosphere, Thermosphere, Exosphere.\n- **Three types of Rocks:** Igneous, Sedimentary, Metamorphic.\n\n## Civics\n- **Equality in Democracy:** Universal Adult Franchise (18+ voting right).\n- **State Government:** Governor, Chief Minister, Council of Ministers, MLA, Legislative Assembly."
    },
    {
      "c": "7", "s": "Hindi", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 7 हिंदी व्याकरण और अपठित गद्यांश टिप्स",
      "desc": "कारक, काल, उपसर्ग, प्रत्यय, मुहावरे और अनुच्छेद लेखन की सरल मार्गदर्शिका।",
      "md": "# कक्षा 7 हिंदी — व्याकरण सार\n\n## मुख्य बिंदु\n- **उपसर्ग:** शब्द के *पहले* जुड़कर नया अर्थ बनाता है (अ + सत्य = असत्य)।\n- **प्रत्यय:** शब्द के *अंत* में जुड़कर नया अर्थ बनाता है (सुंदर + ता = सुंदरता)।\n- **काल के भेद:** भूतकाल, वर्तमान काल, भविष्यत् काल।\n\n## महत्वपूर्ण मुहावरे\n- **अँगूठा दिखाना:** साफ मना कर देना\n- **नौ दो ग्यारह होना:** भाग जाना\n- **ईद का चाँद होना:** बहुत दिनों बाद दिखाई देना"
    },
    {
      "c": "7", "s": "English", "ch": "General Resources", "t": "short_notes",
      "title": "Class 7 English Grammar: Tenses, Voice & Clauses",
      "desc": "Quick reference for active/passive voice, direct/indirect speech, prepositions, and story writing.",
      "md": "# Class 7 English — Grammar Notes\n\n## Active to Passive Voice\n- Active: *The teacher praised Riya.*\n- Passive: *Riya was praised by the teacher.*\n\n## Prepositions\n- **in** (months/years/cities), **on** (days/dates/surfaces), **at** (exact time/small places).\n\n## Story Writing Tips\n- Establish characters & setting quickly, build a clear conflict, end with a satisfying resolution or moral."
    },
    {
      "c": "7", "s": "Sanskrit", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 7 संस्कृत व्याकरण: लकार एवं अव्यय",
      "desc": "लट्, लृट्, लङ् लकार परिचय, प्रमुख अव्यय पद और सुभाषितानि अभ्यास।",
      "md": "# कक्षा 7 संस्कृत — व्याकरण सार\n\n## प्रमुख अव्यय पद\n- **अत्र** (यहाँ), **तत्र** (वहाँ), **कुत्र** (कहाँ), **यथा** (जैसे), **तथा** (वैसे), **अधुना** (अब), **सर्वत्र** (सब जगह)।\n\n## लकार परिचय\n- **लट् लकार:** वर्तमान काल (पठति)\n- **लृट् लकार:** भविष्यत् काल (पठिष्यति)\n- **लङ् लकार:** भूतकाल (अपठत्)"
    },
    {
      "c": "7", "s": "AI", "ch": "Unit 1 – AI Project Cycle", "t": "short_notes",
      "title": "Class 7 AI: The 5-Stage AI Project Cycle",
      "desc": "Problem Scoping, Data Acquisition, Data Exploration, Modelling, and Evaluation explained simply.",
      "md": "# Class 7 AI — AI Project Cycle\n\n1. **Problem Scoping:** Use **4Ws Canvas** (Who, What, Where, Why).\n2. **Data Acquisition:** Collect reliable, unbiased data (sensors, surveys, open datasets).\n3. **Data Exploration:** Visualize patterns using bar charts, pie charts, and line graphs.\n4. **Modelling:** Choose a rule-based or learning-based model.\n5. **Evaluation:** Test accuracy with unseen examples."
    },
    {
      "c": "7", "s": "AI", "ch": "Unit 2 – Data & Computer Vision", "t": "quick_revision",
      "title": "Class 7 AI Quick Revision: Structured vs Unstructured Data",
      "desc": "Key differences between data types, pixels in images, and smart classroom AI uses.",
      "md": "# Class 7 AI — Data & Vision Revision\n\n- **Structured Data:** Tables with rows & columns (attendance sheet, marks table).\n- **Unstructured Data:** Text, audio, photos, videos.\n- **Pixels:** Every digital image is a grid of tiny colored squares called **pixels** (RGB values 0–255)."
    },

    {
      "c": "8", "s": "Mathematics", "ch": "General Resources", "t": "formula_sheet",
      "title": "Class 8 Maths Complete Formula Sheet",
      "desc": "Algebraic identities, linear equations, mensuration, exponents, squares/cubes, and direct/inverse proportion.",
      "md": "# Class 8 Mathematics — Complete Formula Sheet\n\n## Algebraic Identities\n- $(a+b)^2 = a^2 + 2ab + b^2$\n- $(a-b)^2 = a^2 - 2ab + b^2$\n- $(a+b)(a-b) = a^2 - b^2$\n- $(x+a)(x+b) = x^2 + (a+b)x + ab$\n\n## Mensuration\n- **Trapezium:** $A = \\frac{1}{2}(a+b)h$\n- **Cube:** $TSA = 6a^2$, $V = a^3$\n- **Cuboid:** $TSA = 2(lb+bh+hl)$, $V = lbh$\n- **Cylinder:** $CSA = 2\\pi rh$, $TSA = 2\\pi r(r+h)$, $V = \\pi r^2 h$\n\n## Comparing Quantities\n- **Compound Interest:** $A = P\\left(1 + \\frac{R}{100}\\right)^n$, $CI = A - P$\n\n## Proportions\n- **Direct:** $\\frac{x}{y} = k$ | **Inverse:** $x \\cdot y = k$"
    },
    {
      "c": "8", "s": "Mathematics", "ch": "General Resources", "t": "quick_revision",
      "title": "Class 8 Maths Squares, Cubes & Factorization Cheat Sheet",
      "desc": "Fast reference for squares up to 20, cubes up to 10, and factorization methods.",
      "md": "# Class 8 Maths — Quick Cheat Sheet\n\n## Perfect Squares (11–20)\n11²=121, 12²=144, 13²=169, 14²=196, 15²=225, 16²=256, 17²=289, 18²=324, 19²=361, 20²=400\n\n## Factorization Steps\n1. Take out **common factor** first.\n2. Regroup terms in pairs.\n3. Match an algebraic identity.\n4. Check by expanding back."
    },
    {
      "c": "8", "s": "Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 8 Science Complete Notes",
      "desc": "Crop production, microorganisms, coal & petroleum, force & pressure, friction, sound, light, and electricity.",
      "md": "# Class 8 Science — Complete Notes\n\n## Force & Pressure\n- **Pressure** $= \\frac{\\text{Force}}{\\text{Area}}$ (SI unit: **Pascal, Pa**).\n- Smaller area → larger pressure (sharp knife, pointed nail).\n\n## Sound\n- Produced by **vibrations**; needs a medium (cannot travel in vacuum).\n- **Frequency** (Hz) decides pitch; **Amplitude** decides loudness.\n\n## Light\n- **Laws of Reflection:** $\\angle i = \\angle r$; incident ray, normal, reflected ray lie in the same plane.\n\n## Chemical Effects of Current\n- **Electroplating:** Depositing a thin layer of desired metal using electricity (e.g., chromium on bicycle handles)."
    },
    {
      "c": "8", "s": "Social Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 8 SST Complete Notes (History, Geography, Civics)",
      "desc": "1857 Revolt, national movement, resources, agriculture, Indian Constitution, Parliament, and Judiciary.",
      "md": "# Class 8 Social Science (SST) — Core Notes\n\n## History\n- **Revolt of 1857:** Sparked by greased cartridges; key centres: Meerut, Delhi, Kanpur, Jhansi, Lucknow.\n- **Indian National Movement:** Non-Cooperation (1920), Civil Disobedience / Dandi March (1930), Quit India (1942), Independence (1947).\n\n## Geography\n- **Resources:** Natural, Human-made, Human.\n- **Major Crops:** Rice, Wheat, Millets, Cotton, Jute, Tea, Coffee.\n\n## Civics\n- **Fundamental Rights:** Equality, Freedom, Against Exploitation, Freedom of Religion, Cultural & Educational, Constitutional Remedies.\n- **Three Organs of Government:** Legislature (makes laws), Executive (implements laws), Judiciary (interprets laws)."
    },
    {
      "c": "8", "s": "Hindi", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 8 हिंदी व्याकरण: समास, संधि एवं अलंकार",
      "desc": "समास के भेद, संधि के प्रकार, वाक्य भेद और संवाद लेखन के संक्षिप्त नोट्स।",
      "md": "# कक्षा 8 हिंदी — व्याकरण नोट्स\n\n## संधि के तीन प्रकार\n1. **स्वर संधि** (विद्या + आलय = विद्यालय)\n2. **व्यंजन संधि** (जगत् + ईश = जगदीश)\n3. **विसर्ग संधि** (नमः + ते = नमस्ते)\n\n## प्रमुख समास\n- तत्पुरुष, कर्मधारय, द्विगु (संख्यावाचक — *त्रिभुज*), द्वंद्व (और — *माता-पिता*), बहुव्रीहि, अव्ययीभाव।"
    },
    {
      "c": "8", "s": "English", "ch": "General Resources", "t": "short_notes",
      "title": "Class 8 English Grammar & Formal Writing",
      "desc": "Reported speech, modals, passive voice, formal letter to editor, and diary entry rules.",
      "md": "# Class 8 English — Grammar & Writing\n\n## Reported Speech Tense Shift\n- Present Simple → Past Simple\n- Present Continuous → Past Continuous\n- Will → Would | Can → Could | May → Might\n\n## Formal Letter Format\nSender's Address → Date → Receiver's Address → Subject → Salutation → 3 Short Paragraphs (Issue, Impact, Suggestion) → Yours sincerely."
    },
    {
      "c": "8", "s": "Sanskrit", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 8 संस्कृत व्याकरण: सन्धि, प्रत्यय एवं उपसर्ग",
      "desc": "दीर्घ, गुण, वृद्धि संधि, क्त्वा/तुमुन्/ल्यप् प्रत्यय और प्रमुख उपसर्ग।",
      "md": "# कक्षा 8 संस्कृत — मुख्य व्याकरण\n\n## मुख्य प्रत्यय\n- **क्त्वा** (करके): पठ् + क्त्वा = **पठित्वा**\n- **तुमुन्** (के लिए): पठ् + तुमुन् = **पठितुम्**\n- **ल्यप्** (उपसर्ग + करके): प्र + नम् + ल्यप् = **प्रणम्य**\n\n## प्रमुख सन्धि\n- दीर्घ: विद्या + आलयः = **विद्यालयः**\n- गुण: देव + इन्द्रः = **देवेन्द्रः**"
    },
    {
      "c": "8", "s": "AI", "ch": "Unit 1 – Machine Learning Basics", "t": "short_notes",
      "title": "Class 8 AI: Rule-Based vs Learning-Based AI & ML Types",
      "desc": "Supervised, Unsupervised, and Reinforcement Learning with real-world examples.",
      "md": "# Class 8 AI — Machine Learning Basics\n\n## Rule-Based vs Learning-Based\n- **Rule-Based:** Developer writes fixed `if-else` rules.\n- **Learning-Based (ML):** Machine learns patterns automatically from data.\n\n## Types of Machine Learning\n1. **Supervised Learning:** Labeled data (spam vs not-spam, house price).\n2. **Unsupervised Learning:** Unlabeled data, finds clusters (customer grouping).\n3. **Reinforcement Learning:** Learns via rewards & penalties (game-playing bots)."
    },
    {
      "c": "8", "s": "AI", "ch": "Unit 2 – Python for AI", "t": "quick_revision",
      "title": "Class 8 AI Python Starter Cheat Sheet",
      "desc": "Variables, input/output, lists, conditions, and loops for AI projects.",
      "md": "# Class 8 AI — Python Quick Reference\n\n```python\nname = input(\"Enter your name: \")\nmarks = int(input(\"Enter marks: \"))\nif marks >= 90:\n    print(name, \"got Grade A+\")\nelse:\n    print(name, \"keep practicing!\")\n```\n\n- `list`: `scores = [85, 92, 78]`\n- `for` loop: `for s in scores: print(s)`"
    },

    {
      "c": "9", "s": "Mathematics", "ch": "General Resources", "t": "formula_sheet",
      "title": "Class 9 Maths Complete Formula Sheet",
      "desc": "Number systems, polynomials, coordinate geometry, triangles, circles, Heron's formula, surface areas & volumes.",
      "md": "# Class 9 Mathematics — Complete Formula Sheet\n\n## Polynomials\n- $(a+b+c)^2 = a^2+b^2+c^2+2ab+2bc+2ca$\n- $a^3+b^3 = (a+b)(a^2-ab+b^2)$\n- $a^3-b^3 = (a-b)(a^2+ab+b^2)$\n- If $a+b+c=0$, then $a^3+b^3+c^3=3abc$\n\n## Heron's Formula\n- $s = \\frac{a+b+c}{2}$, $A = \\sqrt{s(s-a)(s-b)(s-c)}$\n\n## Surface Areas & Volumes\n- **Cone:** $l = \\sqrt{r^2+h^2}$, $CSA = \\pi rl$, $V = \\frac{1}{3}\\pi r^2 h$\n- **Sphere:** $SA = 4\\pi r^2$, $V = \\frac{4}{3}\\pi r^3$\n- **Hemisphere:** $CSA = 2\\pi r^2$, $TSA = 3\\pi r^2$, $V = \\frac{2}{3}\\pi r^3$"
    },
    {
      "c": "9", "s": "Mathematics", "ch": "General Resources", "t": "pyq",
      "title": "Class 9 Maths High-Yield Theorems & PYQs",
      "desc": "Most important circle theorems, triangle congruence criteria, and mid-point theorem summary.",
      "md": "# Class 9 Maths — Must-Know Theorems\n\n- **Congruence Rules:** SSS, SAS, ASA, AAS, RHS.\n- **Mid-point Theorem:** Line joining mid-points of two sides of a triangle is parallel to the third side and half its length.\n- **Circle Theorems:**\n  1. Equal chords subtend equal angles at the centre.\n  2. Angle at the centre is **double** the angle at the remaining part of the circle.\n  3. Opposite angles of a cyclic quadrilateral sum to $180^\\circ$."
    },
    {
      "c": "9", "s": "Science", "ch": "General Resources", "t": "formula_sheet",
      "title": "Class 9 Science Physics Formulas & Chemistry Laws",
      "desc": "Motion equations, laws of motion, gravitation, work & energy, sound, and atomic structure summary.",
      "md": "# Class 9 Science — Physics Formulas & Key Laws\n\n## Motion Equations\n- $v = u + at$\n- $s = ut + \\frac{1}{2}at^2$\n- $v^2 - u^2 = 2as$\n\n## Force & Gravitation\n- $F = ma$ | Momentum $p = mv$\n- $F = G\\frac{Mm}{r^2}$ ($G = 6.67 \\times 10^{-11}\\text{ N m}^2/\\text{kg}^2$)\n- $g = 9.8\\text{ m/s}^2$, $W = mg$\n\n## Work, Energy & Power\n- $W = F \\cdot s$ | $KE = \\frac{1}{2}mv^2$ | $PE = mgh$ | $P = \\frac{W}{t}$\n\n## Sound\n- $v = \\lambda \\nu$ | Echo minimum distance $\\approx 17.2\\text{ m}$\n\n## Chemistry Laws\n- Law of Conservation of Mass & Law of Constant Proportions."
    },
    {
      "c": "9", "s": "Social Science", "ch": "General Resources", "t": "short_notes",
      "title": "Class 9 SST Complete Notes (History, Geo, Civics, Eco)",
      "desc": "French Revolution, Russian Revolution, India's physical features, democracy, constitution, and poverty.",
      "md": "# Class 9 Social Science (SST) — Core Notes\n\n## History\n- **French Revolution (1789):** Storming of Bastille, Liberty-Equality-Fraternity, Estates General.\n- **Russian Revolution (1917):** Bolsheviks led by Lenin, end of Tsarist autocracy.\n\n## Geography\n- **Physical Features of India:** Himalayas, Northern Plains, Peninsular Plateau, Indian Desert, Coastal Plains, Islands.\n- **Climate:** Monsoon winds, western disturbances, advancing vs retreating monsoon.\n\n## Civics & Economics\n- **Democracy:** Free & fair elections, rule of law, one person–one vote–one value.\n- **Factors of Production:** Land, Labour, Physical Capital, Human Capital."
    },
    {
      "c": "9", "s": "Hindi", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 9 हिंदी व्याकरण एवं लेखन (स्पर्श/क्षितिज)",
      "desc": "उपसर्ग-प्रत्यय, समास, वाक्य भेद, अलंकार, पत्र और संवाद लेखन का पूरा सार।",
      "md": "# कक्षा 9 हिंदी — व्याकरण व लेखन\n\n## अलंकार\n- **अनुप्रास:** एक ही वर्ण की आवृत्ति (*चारु चंद्र की चंचल किरणें*)\n- **यमक:** एक शब्द के भिन्न अर्थ (*कनक-कनक ते सौ गुनी*)\n- **उपमा:** तुलना (सा, से, सी, सम)\n- **रूपक:** सीधा आरोप (*चरण कमल*)\n\n## लेखन कौशल\n- **अनुच्छेद लेखन:** एक ही पैराग्राफ, सटीक शब्द-सीमा (80–100 शब्द)\n- **संवाद लेखन:** स्वाभाविक भाषा, विराम चिह्नों का सही प्रयोग।"
    },
    {
      "c": "9", "s": "English", "ch": "General Resources", "t": "short_notes",
      "title": "Class 9 English Grammar & Writing Booster",
      "desc": "Determiners, subject-verb concord, reported speech, descriptive paragraph, and story writing.",
      "md": "# Class 9 English — Exam Booster\n\n## Subject-Verb Concord Rules\n- *Each / Everyone / Either / Neither* take a **singular verb**.\n- Subjects joined by *and* take a plural verb (unless expressing one idea, e.g., *Bread and butter is*).\n- With *along with / as well as*, match verb to the **first subject**.\n\n## Editing & Omission Tip\nCheck: **Tenses → Articles/Determiners → Prepositions → Subject-Verb Agreement → Pronouns**."
    },
    {
      "c": "9", "s": "Sanskrit", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 9 संस्कृत व्याकरण: कारक, सन्धि एवं वाच्य",
      "desc": "उपपद विभक्ति, स्वर-व्यंजन संधि, शब्द रूप और चित्र वर्णन के नियम।",
      "md": "# कक्षा 9 संस्कृत — व्याकरण सार\n\n## प्रमुख उपपद विभक्तियाँ\n- **द्वितीया:** अभितः, परितः, सर्वतः, प्रति\n- **तृतीया:** सह, साकम्, अलम् (मना करने अर्थ में)\n- **चतुर्थी:** नमः, स्वाहा, रुच्\n- **पञ्चमी:** ऋते, बहिः\n\n## चित्र वर्णन नियम\n5 सरल और शुद्ध संस्कृत वाक्य बनाएँ — कर्ता और क्रिया के वचन/पुरुष का ध्यान रखें।"
    },
    {
      "c": "9", "s": "AI", "ch": "Unit 1 – AI Reflection & Project Cycle", "t": "short_notes",
      "title": "Class 9 AI (417) Complete Notes: Project Cycle, Data Literacy & Ethics",
      "desc": "CBSE Subject Code 417 core notes covering 4Ws canvas, system maps, data literacy, and AI ethics.",
      "md": "# Class 9 AI (Code 417) — Core Notes\n\n## 5 Stages of AI Project Cycle\n1. **Problem Scoping** (4Ws Canvas + Stakeholder Analysis)\n2. **Data Acquisition** (Training Data vs Testing Data)\n3. **Data Exploration** (Charts, trends, outliers)\n4. **Modelling** (Rule-based vs Learning-based; Neural Networks)\n5. **Evaluation** (Model accuracy & reliability)\n\n## AI Ethics Pillars\n- **Fairness & Bias Mitigation**\n- **Data Privacy & Consent**\n- **Accountability & Transparency**\n- **Inclusion**"
    },
    {
      "c": "9", "s": "AI", "ch": "Unit 2 – Python Programming", "t": "formula_sheet",
      "title": "Class 9 AI Python Syntax & Control Flow Cheat Sheet",
      "desc": "Data types, operators, conditionals, loops, lists, and exam-ready Python snippets.",
      "md": "# Class 9 AI — Python Cheat Sheet\n\n## Core Data Types\n`int`, `float`, `str`, `bool`, `list`, `tuple`, `dict`\n\n## Useful List Methods\n- `a.append(x)` — add at end\n- `a.insert(i, x)` — add at index `i`\n- `a.remove(x)` — remove first occurrence\n- `len(a)`, `sum(a)`, `max(a)`, `min(a)`\n\n## Loop Example\n```python\ntotal = 0\nfor i in range(1, 11):\n    total += i\nprint(\"Sum =\", total)\n```"
    },

    {
      "c": "10", "s": "Mathematics", "ch": "General Resources", "t": "formula_sheet",
      "title": "Class 10 Maths Board Exam Complete Formula Sheet",
      "desc": "Every CBSE Class 10 board formula: quadratics, AP, triangles, coordinate geometry, trigonometry, circles, statistics, probability.",
      "md": "# Class 10 Mathematics — Board Formula Sheet\n\n## Quadratic Equations\n- $ax^2 + bx + c = 0 \\Rightarrow x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a}$\n- Discriminant $D = b^2 - 4ac$: $D>0$ (2 distinct real), $D=0$ (equal real), $D<0$ (no real)\n\n## Arithmetic Progression (AP)\n- $a_n = a + (n-1)d$\n- $S_n = \\frac{n}{2}[2a + (n-1)d] = \\frac{n}{2}(a + l)$\n\n## Coordinate Geometry\n- **Distance:** $\\sqrt{(x_2-x_1)^2 + (y_2-y_1)^2}$\n- **Section:** $\\left(\\frac{mx_2+nx_1}{m+n}, \\frac{my_2+ny_1}{m+n}\\right)$\n- **Midpoint:** $\\left(\\frac{x_1+x_2}{2}, \\frac{y_1+y_2}{2}\\right)$\n\n## Trigonometry Identities\n- $\\sin^2\\theta + \\cos^2\\theta = 1$\n- $1 + \\tan^2\\theta = \\sec^2\\theta$\n- $1 + \\cot^2\\theta = \\csc^2\\theta$\n\n## Statistics & Probability\n- Mean: $\\bar{x} = a + \\frac{\\sum f_i d_i}{\\sum f_i}$ | $P(E) = \\frac{\\text{Favourable}}{\\text{Total}}$, $P(E)+P(\\bar{E})=1$"
    },
    {
      "c": "10", "s": "Mathematics", "ch": "General Resources", "t": "pyq",
      "title": "Class 10 Maths Board PYQs & Proof Checklist",
      "desc": "Key CBSE proofs: √2 irrationality, BPT (Thales), tangent theorem, and trigonometry value table.",
      "md": "# Class 10 Maths — High-Yield Proofs\n\n## Must-Practice Board Proofs\n1. Prove that $\\sqrt{2}$ (or $\\sqrt{3}, \\sqrt{5}$) is irrational.\n2. **Basic Proportionality Theorem (BPT / Thales Theorem)**.\n3. Lengths of two tangents drawn from an external point to a circle are equal.\n\n## Trig Exact Values\n| Angle | $0^\\circ$ | $30^\\circ$ | $45^\\circ$ | $60^\\circ$ | $90^\\circ$ |\n|---|---|---|---|---|---|\n| $\\sin$ | $0$ | $1/2$ | $1/\\sqrt{2}$ | $\\sqrt{3}/2$ | $1$ |\n| $\\cos$ | $1$ | $\\sqrt{3}/2$ | $1/\\sqrt{2}$ | $1/2$ | $0$ |\n| $\\tan$ | $0$ | $1/\\sqrt{3}$ | $1$ | $\\sqrt{3}$ | Not def. |"
    },
    {
      "c": "10", "s": "Science", "ch": "General Resources", "t": "formula_sheet",
      "title": "Class 10 Science Board Formula & Equation Sheet",
      "desc": "Electricity, magnetism, light mirror/lens formulas, chemical reactions, acids-bases, and carbon compounds.",
      "md": "# Class 10 Science — Board Formulas & Equations\n\n## Light — Reflection & Refraction\n- **Mirror:** $\\frac{1}{f} = \\frac{1}{v} + \\frac{1}{u}$, $m = -\\frac{v}{u}$\n- **Lens:** $\\frac{1}{f} = \\frac{1}{v} - \\frac{1}{u}$, $m = \\frac{v}{u}$\n- **Power:** $P = \\frac{1}{f\\text{ (m)}}$ (unit: **Dioptre, D**)\n- **Snell's Law:** $n = \\frac{\\sin i}{\\sin r}$\n\n## Electricity\n- **Ohm's Law:** $V = IR$\n- **Series:** $R_s = R_1 + R_2 + \\dots$ | **Parallel:** $\\frac{1}{R_p} = \\frac{1}{R_1} + \\frac{1}{R_2} + \\dots$\n- **Power & Heat:** $P = VI = I^2R = \\frac{V^2}{R}$, $H = I^2Rt$\n\n## Important Chemical Formulas\n- Baking Soda: $\\text{NaHCO}_3$ | Washing Soda: $\\text{Na}_2\\text{CO}_3\\cdot 10\\text{H}_2\\text{O}$\n- Bleaching Powder: $\\text{CaOCl}_2$ | POP: $\\text{CaSO}_4\\cdot\\frac{1}{2}\\text{H}_2\\text{O}$"
    },
    {
      "c": "10", "s": "Social Science", "ch": "General Resources", "t": "quick_revision",
      "title": "Class 10 SST Board Timeline, Maps & Key Terms",
      "desc": "Nationalism in India timeline, federalism, money & credit, sectors of economy, and board map points.",
      "md": "# Class 10 SST — Board Quick Revision\n\n## History Key Dates (Nationalism in India)\n- **1915:** Gandhi returns to India\n- **1917:** Champaran Satyagraha\n- **1919:** Rowlatt Act & Jallianwala Bagh\n- **1920:** Non-Cooperation Movement\n- **1930:** Dandi March / Civil Disobedience\n- **1931:** Gandhi-Irwin Pact\n- **1932:** Poona Pact\n\n## Economics\n- **Three Sectors:** Primary (agriculture), Secondary (manufacturing), Tertiary (services).\n- **Formal Credit:** Banks & Cooperatives (supervised by **RBI**).\n\n## Civics\n- **Power Sharing:** Horizontal (Legislature/Executive/Judiciary) & Vertical (Union/State/Local)."
    },
    {
      "c": "10", "s": "Hindi", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 10 हिंदी बोर्ड व्याकरण एवं लेखन (स्पर्श/क्षितिज)",
      "desc": "रचना के आधार पर वाक्य भेद, वाच्य, पद परिचय/पदबंध, अलंकार, विज्ञापन व ई-मेल लेखन।",
      "md": "# कक्षा 10 हिंदी — बोर्ड व्याकरण\n\n## रचना के आधार पर वाक्य भेद\n- **सरल वाक्य:** एक मुख्य क्रिया (*राम पुस्तक पढ़ता है।*)\n- **संयुक्त वाक्य:** योजक शब्दों (और, किंतु, परंतु, इसलिए) से जुड़े स्वतंत्र वाक्य।\n- **मिश्र वाक्य:** एक प्रधान उपवाक्य और एक या अधिक आश्रित उपवाक्य (जो, क्योंकि, यदि...तो)।\n\n## वाच्य के तीन भेद\n- कर्तृवाच्य, कर्मवाच्य, भाववाच्य।\n\n## विज्ञापन / ई-मेल लेखन\nस्पष्ट शीर्षक, मुख्य विशेषताएँ, संपर्क जानकारी और साफ-सुथरा बॉक्स।"
    },
    {
      "c": "10", "s": "English", "ch": "General Resources", "t": "short_notes",
      "title": "Class 10 English Board Writing & Grammar Guide",
      "desc": "Analytical paragraph, formal letters (editor, order, complaint, enquiry), and grammar accuracy checklist.",
      "md": "# Class 10 English — Board Guide\n\n## Analytical Paragraph Structure\n1. **Introduction (1–2 lines):** State what the chart/table/data shows.\n2. **Body (5–6 lines):** Compare highs, lows, trends, and exact figures.\n3. **Conclusion (1–2 lines):** Summarize the main takeaway.\n\n## Formal Letter Types\n- Letter to the Editor (awareness & suggestions)\n- Placing an Order (table of items, quantity, specs)\n- Complaint Letter (bill no., issue, action expected)\n- Enquiry Letter (course/product details, fees, timings)"
    },
    {
      "c": "10", "s": "Sanskrit", "ch": "General Resources", "t": "short_notes",
      "title": "कक्षा 10 संस्कृत बोर्ड व्याकरण (शेमुषी)",
      "desc": "सन्धि, समास, प्रत्यय, वाच्य परिवर्तन, समय लेखन और अशुद्धि संशोधन के त्वरित नियम।",
      "md": "# कक्षा 10 संस्कृत — बोर्ड व्याकरण\n\n## समय लेखन\n- 7:00 → **सप्तवादनम्**\n- 7:15 → **सपाद-सप्तवादनम्**\n- 7:30 → **सार्ध-सप्तवादनम्**\n- 7:45 → **पादोन-अष्टवादनम्**\n\n## मुख्य समास\n- तत्पुरुष, कर्मधारय, बहुव्रीहि, द्वंद्व, अव्ययीभाव।\n\n## वाच्य परिवर्तन\n- कर्तृवाच्य → कर्ता (प्रथमा), कर्म (द्वितीया)\n- कर्मवाच्य → कर्ता (तृतीया), कर्म (प्रथमा)"
    },
    {
      "c": "10", "s": "AI", "ch": "Unit 1 – Evaluating Models", "t": "formula_sheet",
      "title": "Class 10 AI (417) Evaluation Metrics & Confusion Matrix",
      "desc": "Accuracy, Precision, Recall, F1 Score formulas with worked examples for CBSE Board Exam.",
      "md": "# Class 10 AI (Code 417) — Model Evaluation\n\n## Confusion Matrix\n| | Predicted Yes | Predicted No |\n|---|---|---|\n| **Actual Yes** | **TP** (True Positive) | **FN** (False Negative) |\n| **Actual No** | **FP** (False Positive) | **TN** (True Negative) |\n\n## Must-Memorize Formulas\n- **Accuracy** $= \\frac{TP + TN}{TP + TN + FP + FN}$\n- **Precision** $= \\frac{TP}{TP + FP}$ *(important when FP is costly, e.g. spam filter)*\n- **Recall** $= \\frac{TP}{TP + FN}$ *(important when FN is costly, e.g. cancer detection)*\n- **F1 Score** $= 2 \\times \\frac{\\text{Precision} \\times \\text{Recall}}{\\text{Precision} + \\text{Recall}}$"
    },
    {
      "c": "10", "s": "AI", "ch": "Unit 2 – NLP & Computer Vision", "t": "short_notes",
      "title": "Class 10 AI (417) NLP Pipeline & Bag of Words Notes",
      "desc": "Sentence segmentation, tokenisation, stopwords, stemming vs lemmatisation, TF-IDF, and CNN basics.",
      "md": "# Class 10 AI (Code 417) — NLP & Computer Vision\n\n## NLP Text Normalisation Steps\n1. **Sentence Segmentation** — split paragraph into sentences\n2. **Tokenisation** — split sentences into tokens (words/symbols)\n3. **Stopwords Removal** — remove *is, the, and, of*\n4. **Case Conversion** — convert to lowercase\n5. **Stemming vs Lemmatisation** — stemming cuts suffixes (*studies → studi*); lemmatisation returns valid root word (*studies → study*).\n\n## Feature Extraction\n- **Bag of Words (BoW):** Counts word occurrences across documents.\n- **TF-IDF:** Highlights words frequent in one document but rare overall."
    }
  ]$json$::jsonb;
  v_row jsonb;
BEGIN
  SELECT id INTO v_uploader
  FROM public.profiles
  WHERE role IN ('admin', 'teacher')
  ORDER BY CASE WHEN role = 'admin' THEN 0 ELSE 1 END, created_at ASC
  LIMIT 1;

  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin/teacher profile found; skipping study_materials seed.';
    RETURN;
  END IF;

  FOR v_row IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    IF NOT EXISTS (
      SELECT 1 FROM public.study_materials m
      WHERE m.student_class = v_row->>'c'
        AND m.subject = v_row->>'s'
        AND m.title = v_row->>'title'
    ) THEN
      INSERT INTO public.study_materials (
        title,
        description,
        subject,
        student_class,
        chapter_title,
        resource_type,
        academic_session,
        source_label,
        markdown_content,
        file_url,
        file_type,
        uploaded_by,
        review_status,
        reviewed_by,
        reviewed_at
      ) VALUES (
        v_row->>'title',
        v_row->>'desc',
        v_row->>'s',
        v_row->>'c',
        v_row->>'ch',
        v_row->>'t',
        '2026-27',
        'DLMS Curated',
        v_row->>'md',
        'internal://markdown',
        'markdown',
        v_uploader,
        'approved',
        v_uploader,
        v_now
      );
    END IF;
  END LOOP;
END;
$$;
