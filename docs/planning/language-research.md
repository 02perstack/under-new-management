# Which languages should Under New Management speak?

Researched 10 December 2026. Game facts come from `main` at commit `47d603a` (pull request 407). Web sources are numbered and listed at the end.

## The short answer

**Do these three first: Indonesian, Vietnamese, Brazilian Portuguese.**

- Each has a large factory workforce (about 32, 20 and 21 million people in industry) [2].
- Their countries score "weak" to "middling" in English: 469, 489 and 469, against 615 for the top country [3].
- All three use Latin letters, and the game's fonts already hold the letters they need.
- Nothing about them needs right-to-left layout or special shaping.

**Before any of them, fix four things in the game** (part 4). Today a translation pack cannot translate many of the messages the game writes during play, so no new language can be complete.

**If scarcity matters more to you than cost, put Bengali in place of Portuguese.** Bengali is the best next language: Bangladesh's factory output grew about 8% a year [2], I found no Bengali version of the main free factory training programme [6], and computers are common among its web users [4]. It needs a new font.

**Indigenous languages** are a separate track, led by the communities themselves (part 3). They should not be ranked by head count.

## How sure am I?

| Data | How good |
|---|---|
| Speaker numbers (Ethnologue 2026, read through Wikipedia) [1] | Fair. Ethnologue splits Arabic and Chinese into several languages. |
| Industry workers [2] | **Estimate.** I multiplied labour force × employment rate × industry share. "Industry" also counts mining, building and utilities, so it is larger than factory work alone. |
| Factory output growth [2] | Good, but it is the average of 2021–2025, which includes the bounce back after the pandemic. |
| English scores (EF index 2026) [3] | Weak to fair. It tests people who choose to take an online test, mostly office workers and students. Factory workers will usually score lower. |
| Computer share [4] | Weak. It is the share of **web page views** from computers, not the share of people who own one. |
| How much free lean training exists in each language | **Weakest.** I found no study that measures it. Ratings below are my judgement. |
| Indigenous speaker numbers | Mixed. Different censuses ask different questions. |

I did not interview anyone, and no translator or native speaker has checked this.

## 1. Ranked languages

"Speakers" is first plus second language, in millions [1]. "Workers" is industry workers in the main countries, in millions [2]. "Free training" is my judgement of what already exists: **scarce**, **some** or **plenty**.

### First wave

| Rank | Language | Speakers | Workers (main countries) | English score | Free training | Why | Technical work |
|---|---|---|---|---|---|---|---|
| 0 | Spanish (finish it) | 561 | Mexico 15, Colombia 5, Argentina 4, Peru 3 | Mexico 431, Colombia 481 | Some | Already partly done. Mexico's English is very weak. | Finish untranslated screens; native review. |
| 1 | Indonesian | 255 | Indonesia 32 | 469 | Some [6] | Big, growing workforce; computers lead web use (60%) [4]. | Pack only. Comma decimals. |
| 2 | Vietnamese | 97 | Vietnam 20 | 489 | Some [6] | Industry is 35% of all jobs; output grew 7.5% a year [2]. | Pack only. Fonts checked. Comma decimals. |
| 3 | Portuguese (Brazil first) | 269 | Brazil 21; Angola 1, Mozambique 1 | 469 | Some | Large workforce; half of web use is on computers [4]; also serves Africa. | Pack only. Comma decimals. |

### Second wave

| Rank | Language | Speakers | Workers | English score | Free training | Why | Technical work |
|---|---|---|---|---|---|---|---|
| 4 | Bengali | 274 | Bangladesh 13 (plus India) | 503 | Scarce | Fast growth (8%); garment and furniture plants; computers 59% [4]. | New font; complex shaping; Indian-style digit grouping (12,00,000). |
| 5 | Chinese (Simplified) | 1,183 (Mandarin) | China 233 | 466 | Plenty (assumed) | By far the biggest workforce. Ranked here because material already exists and reaching players inside China is uncertain. | Large Chinese font (adds several MB to the browser build, estimate); line breaking. |
| 6 | Hindi | 611 | India 153 (many languages) | 479 | Scarce to some | India's output grew 8% a year [2]. But only 16% of web use is on computers [4], and many engineers study in English. | Heading font has Hindi letters, body font does not; add one. Indian digit grouping. |
| 7 | Turkish | 94 | Türkiye 9 | 484 | Some | Strong industry, 6% growth. | Pack only. Comma decimals; dotted/dotless i in capitals. |
| 8 | Arabic (Modern Standard) | 335 (plus dialects) | Egypt 10, Saudi Arabia 4, Algeria 4, Iraq 3, Morocco 3 | 405–492 | Scarce to some | Many countries at once; weak English. | Right-to-left layout; new font; test every screen. |
| 9 | Thai | 71 | Thailand 9 | 406 | Scarce to some | Very weak English; established factory sector. Computers only 16% [4]. | New font; turn on line-break data (see part 4). |
| 10 | French | 334 | France 6; Morocco, Algeria, Côte d'Ivoire, Cameroon, Senegal, DR Congo | Francophone Africa 399–492 | Some to plenty [6] | Reaches much of Africa. | Pack only. Space for thousands, comma decimals. |

### Later wave

All of these would benefit. They come later because the group is smaller, training or English is easier to get, computers or internet are rarer, or the technical work is larger. Order inside each row group is rough.

| Language | Speakers | Main workforce fact | Why later | Technical work |
|---|---|---|---|---|
| Urdu | 246 | Pakistan 20 million, English 496 | **Strong case; first of this group.** Needs right-to-left and a suitable font. | Right-to-left; Nastaliq-style font preferred |
| Persian (Farsi, Dari) | 82+ | Iran 9, English 462 | Right-to-left; reaching players in Iran and Afghanistan may be hard | Right-to-left; Arabic-script font |
| Amharic | 78 | Ethiopia: 7% growth; computers 55% [4] | Only 22% online [2]. Government kaizen programme exists [7] | Ethiopic font |
| Swahili | 95 | Tanzania 3, Kenya 3 | Many users manage in English; 31–35% online | Pack only |
| Khmer | not in list | Cambodia 3, growth 10%, English 397 | Small group but very high need | Khmer font; line-break data |
| Burmese | not in list | Myanmar 4 | Factory output has been shrinking | Myanmar font; line-break data |
| Uzbek | not in list | Uzbekistan 3, growth 7%, English 421 | Smaller group | Pack only (Latin) |
| Russian | 210 | Russia 18, Central Asia | Plenty of material exists | Fonts mostly fine (headings fall back to a plainer font) |
| Tagalog / Filipino | 87 | Philippines 10, English 565 | English widely used | Pack only |
| Tamil, Telugu, Marathi, Gujarati, Kannada | 86, 96, 99, 62, 59 | India's factory states | Add after Hindi shows demand | One font each (Marathi shares Hindi's) |
| Punjabi (both scripts) | 90+ (Western) | Pakistan, India | Many read Urdu or Hindi | Right-to-left or Gurmukhi font |
| Odia, Malayalam, Assamese, Bhojpuri | not in list or 53 | India | Smaller or covered by Hindi | One font each |
| Hausa | 94 | Nigeria 19 million industry workers | Low computer access; English official | Latin; check hooked letters |
| Yoruba, Igbo, Nigerian Pidgin | 53, —, 121 | Nigeria | Many use English | Latin; check dotted letters |
| Oromo, Somali, Kinyarwanda | not in list | Ethiopia, Somalia (English 395), Rwanda (415) | Small industry or low access | Latin |
| Malagasy, Haitian Creole | not in list | English 455, 454 | Low access | Latin |
| Javanese, Sundanese | 69, — | Indonesia | Indonesian already reaches most | Latin |
| Nepali, Sinhala | not in list | Nepal 2, Sri Lanka 2 | Smaller groups | Hindi font; Sinhala font |
| Pashto, Kurdish | not in list | Afghanistan, Iraq | Low access | Right-to-left |
| Kazakh, Kyrgyz, Tajik, Mongolian, Azerbaijani | not in list | English 405–451 | Smaller groups | Latin or Cyrillic |
| Lao | not in list | English 449 | Small | Lao font; line-break data |
| Malay | not in list | Malaysia 5, English 574 | Indonesian pack gets close; English good | Pack only |
| Traditional Chinese / Cantonese | 86 (Yue) | Taiwan, Hong Kong | Plenty of material | Shares Chinese font work |
| Japanese | 126 | Japan 16, English 450 | Home of lean; plenty of material. Good for sales reach, less for access | Japanese font; line-break data |
| Korean | 82 | Korea 7 | Plenty of material | Korean font |
| German, Italian | 133, 66 | 11, 6 | Plenty of material | Pack only |
| Polish, Romanian, Czech, Hungarian, Serbian, Bulgarian, Greek, Ukrainian | not in list | Central and Eastern Europe | Good access to training; English mostly strong | Latin or Cyrillic; Greek needs its body font checked |
| Hebrew, Dutch, Nordic languages | not in list | — | Strong English or plenty of material | Hebrew is right-to-left |

## 2. What the computer figures mean for you

Web page views from computers in November 2026 [4]: Indonesia 60%, Bangladesh 59%, Ethiopia 55%, Brazil 49%, Pakistan 49%, Mexico 46%, China 44%, Worldwide 38%, Egypt 34%, Philippines 34%, Nigeria 25%, Türkiye 17%, Thailand 16%, India 16%. (Vietnam's page returned the worldwide numbers, so I treat it as unknown.)

The game has Windows and browser builds. In India, Thailand, Türkiye and Nigeria most web use is on phones, so **translation alone will not reach them**. Phone and touch support, or classroom use on shared computers, would matter as much as language. Internet use is only 34% in the least developed countries [5], so a download that works offline and can be passed on is valuable there.

## 3. Indigenous and native languages

You asked for these. They matter for a different reason than the languages above: the goal is respect, language survival and local jobs, not reaching the most people. Most speakers also speak English, Spanish or another large language. A factory game in the language can help show that it works for modern technical life.

| Region | Language | Speakers (what was counted) | Script and font status |
|---|---|---|---|
| United States | Navajo | about 155,000–170,000 [8] | Latin; fonts hold the letters |
| | Dakota / Lakota | about 19,000–20,000 [8] | Latin; fine in body font, heading font misses ȟ |
| | Cherokee | about 10,000–12,000 [8] | **Own script; no font in the game** |
| | Choctaw, Ojibwe | about 7,000–10,000 [8] | Latin |
| Alaska | Central Yup'ik | about 10,000 (old, weak source) [10] | Latin. **Its code `esu` is rejected by the game** (part 4) |
| | Iñupiaq | about 2,000–3,500 (weak) [10] | Latin. Some codes (`esi`, `esk`) also rejected |
| Greenland | Greenlandic | about 46,000–57,000 [10] | Latin |
| Canada | Cree | 87,875 can converse [9] | Latin or syllabics; **no syllabics font** |
| | Inuktitut | about 40,000 [9] | Syllabics or Latin; **no syllabics font** |
| | Ojibway, Oji-Cree | 26,165 and 15,305 [9] | Same |
| | Dene, Innu, Mi'kmaq | about 9,000–12,000 each [9] | Mostly Latin; Dene may use syllabics |
| Mexico, Central America | Nahuatl | about 1.65 million [12] | Latin |
| | K'iche' and other Mayan languages | K'iche' over 1 million [12] | Latin |
| South America | Quechua | 5–8 million [12] | Latin |
| | Guaraní | 5–6 million [12] | Latin; fonts hold the letters |
| | Aymara | 1–2.5 million [12] | Latin |
| | Mapudungun | about 500,000 (weak) [12] | Latin |
| Australia | Yumplatok (Torres Strait Creole) | 7,596 at home [11] | Latin |
| | Kriol | 7,403 [11] | Latin |
| | Djambarrpuyngu, Pitjantjatjara, Warlpiri | 3,839; 3,399; 2,592 [11] | Latin with underlined letters; fonts hold those tested |
| | 160 or so others | 167 languages used at home in total [11] | Mostly Latin |
| Pacific | Tok Pisin | about 4–6 million, mostly second language [13] | Latin |
| | Fijian, Samoan, Tongan | roughly 300,000–700,000; 200,000–500,000; 100,000–190,000 [13] | Latin; fonts hold ʻ and long vowels |
| | Bislama, Māori, Tahitian, Hawaiian | about 200,000; about 200,000; 50,000–128,000; about 20,000 fluent [13] | Latin |
| | Solomons Pijin, Chamorro, Marshallese | no figure found | Latin |
| Asia | Santali | about 7.4 million (India, 2011) [14] | Own script (Ol Chiki) or others; **no font** |
| North Africa | Amazigh languages | about a quarter of Morocco; the count is disputed [15] | Tifinagh or Latin; **no Tifinagh font** |
| Others | Sámi, Ainu, Gondi, Salish and Tlingit languages, African and Asian minority languages | not researched | Salish-type letters are missing from the game's fonts |

**Which could use the training most?** Where there is local industry or a training body, and the language is used at work or school. My guesses, to be tested by asking: Tok Pisin, Quechua, Guaraní, Greenlandic (fish processing), Inuktitut, Navajo, and tribal enterprises that already manufacture (Cherokee Nation Industries is one [16]). Tok Pisin is a national working language more than an Indigenous minority one, and is likely the largest single gain in the Pacific.

**How to do it properly**

- **Invite, do not translate for them.** Communities decide whether their language goes in, who translates, and who may reuse the result.
- **No machine translation.** Quality is often poor and communities have objected to outside use of their language data. Te Hiku Media (Māori) guards its data under its own licence [17].
- Ask about **licence terms** first. The game is MIT licensed, which lets anyone reuse anything. A community may want its translation kept separate under its own terms.
- Some words (kaizen, takt, cash flow) may have no agreed term. Plan time and pay for that work.
- A **small first set** (menus, the first workshop, the glossary) is a good offer. The pack format already allows part translations; the rest stays English.
- The pack system is the right route: a community can make and share a pack without waiting for a release.

## 4. Technical work in the game

### How much text there is

Measured from the repository. Word counts are of the English.

| Item | Amount |
|---|---|
| Interface and learning messages in the translation tables | 4,548 messages, about 24,200 words |
| Machine and catalogue names | 318 entries, about 1,100 words (estimated from the Spanish) |
| **Total a pack translates** | **about 25,000 words** |
| Text in `Training/` files that no table holds | about 9,400 words in 998 strings. I did not check how much appears on screen. |
| Messages built during play, handled by Spanish-only patterns | 499 patterns. Packs cannot translate these. |

Rough effort per language (estimate, not a quote): 25,000 words is about 12 working days for one translator, plus about a third as long for review by someone who knows factory work.

Spanish runs about **17% longer** than English overall. Short labels (10 characters or fewer) are typically 20% longer, and one in ten is **twice** as long. Expect German, French and Russian to need as much or more, and test buttons first.

A full pack for a three-byte script (Hindi, Thai, Bengali) comes to about 0.8 MB, within the 2 MB limit.

### Fix before any new language

1. **Messages written during play.** The patterns for them exist only in Spanish. A pack language shows them in English.
2. **Word order.** A translation must keep the `%s` and `%d` blanks in the English order, or the pack is rejected. Japanese, Korean, Hindi, Turkish, Bengali and others often need a different order. 673 messages have two or more blanks. Named or numbered blanks would solve it.
3. **Numbers, money and days.** Every language except Spanish gets `$12,000`. Most need a different decimal sign or grouping. Money symbol choice is only `$`, `€`, `£`. Short weekday names stay English.
4. **The blank template hides some English.** Catalogue entries are empty with only an ID, so a translator cannot see what to translate.

Two smaller ones:

- The pack loader rejects any language code that **starts** with `es` or `en`. That blocks Central Yup'ik (`esu`) and some Iñupiaq codes. It should reject only `es` and `en` exactly.
- Codes with a script part, such as `zh_Hans`, are rejected. `zh_CN` works.

A player can install at most eight packs at once.

Also, about 345 interface strings were set straight in code with no Spanish entry when measured on 2 December 2026 (`docs/KNOWN_LIMITATIONS.md`); packs may miss these too.

### Fonts and layout

Checked with Godot 4.7.2 and a font reading tool:

| Script | In the game now? | Work |
|---|---|---|
| Latin, including Vietnamese, Turkish, Polish | Yes, except Hausa ƙ in the body font | Minor testing |
| Cyrillic | Body yes, headings use the built-in fallback | Minor |
| Greek, Hebrew | Built-in fallback only | Test |
| Devanagari (Hindi, Marathi, Nepali) | Headings only | Add body font |
| Arabic, Urdu, Persian, Bengali, Tamil, Telugu, Thai, Ethiopic, Khmer, Myanmar, Sinhala, Chinese, Japanese, Korean, Cherokee, syllabics, Tifinagh, Ol Chiki | **No** | Add a font for each (the free Noto family covers them) |

- **Browser build:** it has no system fonts to borrow, so missing letters will show as boxes. The Windows build may borrow Windows fonts (not tested).
- **The factory floor** draws its labels with the built-in fallback font, not the game's fonts. A new font must be added there too. That built-in font also lacks letters some Latin alphabets need (Australian underlined letters, Hawaiian ʻ, Lakota ȟ ǧ), so floor labels in those languages would break even though menus work.
- **Complex scripts:** Godot's built-in text engine shapes Hindi, Bengali, Thai and Arabic correctly in principle. I did not test this in the game.
- **Line breaks:** Thai, Khmer, Lao, Burmese and Japanese need "Include Text Server Data" turned on for exports (adds about 4 MB) [18]. It is not set now.
- **Right-to-left:** Godot mirrors menus and panels by itself [18]. It does not mirror the drawn factory floor. The code also has some fixed positions (44) and 29 hand-drawn text calls that need checking. Allow real time for this.

## 5. Suggested order of work

1. Fix the four problems above.
2. Finish Spanish and get one native speaker to review it.
3. Indonesian, Vietnamese, Portuguese. Find one factory-experienced reviewer for each.
4. Add fonts, then Bengali and Hindi.
5. Right-to-left once, then Arabic, Urdu and Persian together.
6. Alongside all of this: open an invitation for community-made packs, including Indigenous languages.

A good cheap check before paying for translation: offer a pack of menus and the first workshop to a training college in each target country and see whether anyone uses it.

## Sources

Read on 10 December 2026.

1. [List of languages by total number of speakers](https://en.wikipedia.org/wiki/List_of_languages_by_total_number_of_speakers) (Ethnologue 2026).
2. [World Bank open data](https://api.worldbank.org/v2/), updated 11 November 2026: `SL.TLF.TOTL.IN`, `SL.UEM.TOTL.ZS`, `SL.IND.EMPL.ZS` (2025), `NV.IND.MANF.KD.ZG` (2021–2025), `IT.NET.USER.ZS` (mostly 2024).
3. [EF English Proficiency Index 2026](https://www.ef.com/wwen/epi/), published November 2026, 117 countries.
4. [StatCounter, desktop vs mobile](https://gs.statcounter.com/platform-market-share/desktop-mobile/worldwide), latest month shown (November 2026), by country.
5. [ITU Facts and Figures 2025](https://www.itu.int/en/mediacentre/Pages/PR-2025-11-17-facts-and-figures.aspx), November 2025.
6. [ILO SCORE implementation guide](https://www.ilo.org/sites/default/files/wcmsp5/groups/public/@ed_emp/@emp_ent/documents/publication/wcms_533375.pdf): online training in English, French, Spanish, Chinese, Vietnamese and Indonesian. Older document; date not confirmed.
7. [JICA Ethiopia kaizen newsletter](https://www.jica.go.jp/project/ethiopia/002/pdf/newsletter_07_01.pdf), older; language of the manual not confirmed.
8. [Languages of the United States](https://en.wikipedia.org/wiki/Languages_of_the_United_States), census survey figures of various years.
9. [Statistics Canada, 2021 Census](https://www12.statcan.gc.ca/census-recensement/2021/as-sa/98-200-X/2021012/98-200-x2021012-eng.cfm).
10. [Inuktitut](https://en.wikipedia.org/wiki/Inuktitut) and [Inuit languages summary](https://nosymag.ca/wiki/indigenous-peoples/inuit-languages/). Weak sources for Alaska and Greenland.
11. [Australian Bureau of Statistics, 2021](https://www.abs.gov.au/statistics/people/aboriginal-and-torres-strait-islander-peoples/language-statistics-aboriginal-and-torres-strait-islander-peoples/2021).
12. [Languages of South America](https://en.wikipedia.org/wiki/Languages_of_South_America), [US Congressional Research Service R46225](https://www.congress.gov/crs_external_products/R/PDF/R46225/R46225.10.pdf), [Peoples of the Americas](https://peopleoftheamericas.org/languages).
13. [Languages of Oceania](https://en.wikipedia.org/wiki/Languages_of_Oceania) and [Centre for Pacific Studies](https://cps.wp.st-andrews.ac.uk/the-pacific/). Rough ranges.
14. [Santali language](https://en.wikipedia.org/wiki/Santali_language) (India census 2011).
15. [Morocco World News on the 2024 census](https://www.moroccoworldnews.com/2024/12/167085/moroccos-language-dilemma-benmoussa-says-92-speak-darija-only-25-amazigh/), December 2024.
16. [ICT News, Cherokee Nation Industries](https://ictnews.org/archive/cherokee-nation-industries-continues-tradition-of-excellence/), older.
17. [ITU, AI and te reo Māori](https://www.itu.int/hub/2022/08/ai-indigenous-languages-maori-te-reo/), August 2022.
18. [Godot: internationalizing games](https://docs.godotengine.org/en/stable/tutorials/i18n/internationalizing_games.html).

Figures from sources 8 to 15 mostly came from search summaries rather than from reading each page. Check them before quoting them publicly.


## 6. Starter pilot handoff — 16 December 2026

**Deferred to V2 by the live #562 roadmap. Preparation only; no translation or external offer has been made.** The sibling technical work #83/#999/#1002 is already in PR #1108 (353 converted legacy patterns, 148 remaining as reported in the PR, English catalogue references and interface-string inventory). That branch's integration and CI must be resolved before creating competing runtime changes. Closed #1000/#1001/#1003 already cover numbered placeholders, configurable separators and supported locale tags. #1004 requires native Spanish review. No machine translation for #1006–1008; use qualified human translation and factory-experienced review across these pilots.

[Starter source worksheet](starter-language-source.json) contains 116 distinct English source strings checked against main `c3da8e1`, with source path, surface and empty columns for four target locales. It covers selected menus, settings, pack installer, Guided First Shift, floor controls and Casual Factory / First Workshop. It is deliberately **not an installable pack or a complete inventory**. Some keys are direct control assignments or composed strings that must be routed through the existing localizer; translating them alone will not change the screen. Refresh against the integrated revision and add missing keys during a played journey before asking anyone to translate. Do not include custom workplace/player data.

| Pilot | Proposed locale | Public training-provider candidate (not contacted) |
|---|---|---|
| Indonesian (#1006) | id_ID | [Politeknik ATMI Surakarta — Manufacturing Technology](https://atmi.ac.id/spmb/prodi-rtm/) |
| Vietnamese (#1007) | vi_VN | [Hanoi High-Tech Vocational College — mechanical equipment manufacturing](https://hht.edu.vn/en/nganh-hoc/introduction-of-mechanical-equipment-manufacturing/) |
| Brazilian Portuguese (#1008) | pt_BR | [SENAI São Bernardo do Campo — mechanical manufacturing](https://www.sp.senai.br/unidade/sbc/tecnologo-em-fabricacao-mecanica) |
| Bengali (#1011; later wave) | bn_BD | [Bangladesh German Technical Training Center, Dhaka — government skills-programme listing](https://sp.sicip.gov.bd/entity/details/eyJpdiI6Ik9CRkpnVzl0dGFFaEt3YklqV1llNmc9PSIsInZhbHVlIjoiTTdjT2w4T1JmdDRyeHBMQ2Jnc2Q1UT09IiwibWFjIjoiNjA5MGQ4ZmM0M2YyNTkyYzQwOTdmODExMTAzNGNlZGFkOGJlZGIyZWJlZmVkMGY4NzJjZWJmMjA2Y2MxNWFkNCIsInRhZyI6IiJ9) |

The public programme pages were checked on 16 December 2026 for subject fit only. These are prospective institutions, not partners. Owner approval, appropriate institutional contact and a completed reviewed pilot precede any offer.

### Translator and reviewer workflow

1. Freeze the intended pilot source revision. Walk title → language selection/install → Guided First Shift (inspect, baseline, move, run, compare) and Casual First Workshop (accept, manufacture, deliver three, commission Mk 2, review). Inventory visible, accessibility, refusal and dynamic strings, and flag missing render hooks. Preserve exact English keys and numbered/typed placeholders. Record glossary decisions for Ghost, WIP, due date, sign-off, commissioning and other process terms. Distinguish interface shorthand from actual safety instructions.
2. Assign human translators; include plain-language and manufacturing context. Leave missing translations empty. If an English term is intentionally retained, record the human review decision separately; source-copy text is not translated coverage. No full translation commission until pilot results are reviewed.
3. Generate existing v1 translation-pack JSON from reviewed rows only: format, version, locale, name, messages, formats. The worksheet itself has a different shape and must not be installed. Verify placeholder signatures, markup and parser limits. Locale conventions do not change currency denomination, tax regime, legal advice or simulation values; do not imply that game dollars were converted into real local currencies.
4. Record translator, language reviewer and factory reviewer names, date, source revision, pack SHA-256, reviewed scope, remaining gaps, and explicit approval. Independent factory review must cover operating meaning, not just spelling. Do not publish private reviewer contact details or invent names. Check actual platform behavior at 960×600, 1440×900 and larger, default and largest text sizes, keyboard/controller focus, dialog buttons and floor labels; use expansion test text for layout only, not as a translation.
5. Offer the reviewed pilot only after owner approval. Suggested message (adapt with a human speaker): “We are developing a free factory-management simulation for practical education. Would your manufacturing programme be interested in trialling a small, reviewed local-language workshop with learners and providing feedback on its usefulness? This is a learning pilot, not a qualification or machine-operating course.” Log actual offer date/channel, response, offered build/pack hash and intended audience; do not mark an unsent invitation as an offer.
6. For an opt-in institutional pilot, record aggregate participant count, starts, completions, successfully completed operating tasks, language blockers, learner and educator comments and consent/retention constraints. Preserve anonymity and avoid collecting unnecessary personal data. Record no-use or declined offers honestly. Owner decides whether use justifies spending on full packs. No usage or funding decision exists today.

### Bengali technical lane (#1010/#1011)

Candidate font: [Noto Sans Bengali upstream v3.011](https://github.com/notofonts/bengali/releases), OFL-1.1; [upstream specimen](https://github.com/notofonts/noto-docs/blob/main/docs/specimen/NotoSansBengali.md). Pin exact archive and font hash; include upstream licence, provenance and notice. No font files have been added in this preparation branch. Add fallback to body, headings and drawn floor labels (not just one UI font); include in Windows/Web exports and confirm actual shaped conjuncts, marks and native digits with a Bengali reviewer. Measure compressed and uncompressed size changes. The current formatter groups in threes; review secondary grouping (3 then 2) and Bengali digit requirements against [CLDR Bangla data](https://unicode.org/cldr/charts/49/summary/bn.html) and [UTS #35 Numbers](https://www.unicode.org/reports/tr35/tr35-numbers.html) before extending the existing format schema. Test decimal, negative, cents, signed difference, grouped large numbers, fallback and unchanged simulation digest. Do not add a separate formatting engine or infer that glyph coverage alone proves correct shaping. Bengali translation remains blocked until actual font evidence and factory review exist.

No acceptance criterion is marked complete by the worksheet or this handoff. Reconcile the live issues and owner-approved sequence after V1.
