-- Iteration 08: complete the arcade PREX 2 catalog after 00–07.
-- Pump Haven ratings: https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- Mix appearances: https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Release tables: https://yuuto.kr/w/펌프_잇_업_THE_PREX_2/수록곡
-- LNAXO's early release guide: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- Early slots: https://web.archive.org/web/20060703044012id_/http://stageclear.net/data_1st.htm
-- https://web.archive.org/web/20060703044012id_/http://stageclear.net/data_2nd.htm
-- Extra slots: https://yuuto.kr/w/펌프_잇_업_EXTRA/수록곡
-- Early Crazy chart credits: https://m.namu.moe/w/펌프%20잇%20업/크리에이터#s-2.1.1
-- Arcade menus: https://youtu.be/_i6ldHN4SuY, https://youtu.be/Vg42b2qCo3k,
-- https://youtu.be/_raIxlqsrJU, https://youtu.be/pkbmTmQjhVI, https://youtu.be/IbfTkGe5jSM
-- Clon's First Love: https://youtu.be/s6aRXcd9X2E
-- Monkey Magic Crazy: https://youtu.be/UhQMqvvRySk
-- Can Can spelling in PREX 2: https://youtu.be/ubvudZ_rTXM
-- Extra chart archive: https://web.archive.org/web/20060703044012id_/http://stageclear.net/data_extra.htm
-- Expert charts and their later ratings: https://youtu.be/1e63UBrCk5o, https://youtu.be/iC9p0H2DsPs,
-- https://youtu.be/czLRZ8gGf9A, https://youtu.be/OfmUKMXApDY, https://youtu.be/NSOzaKHPkJM, https://youtu.be/wqwV2rBK-eM
-- First PREX menu: https://youtu.be/pBo66QH4-3o, https://youtu.be/3p2cp6HlPEI, https://youtu.be/H61bcaDnTtA
-- Apply once after 07: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _prex2_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL);
INSERT INTO _prex2_release VALUES
    ('1st',        'The 1st Dance Floor'),
    ('2nd',        '2nd Ultimate Remix'),
    ('OBG',        '3rd O.B.G'),
    ('SE',         'The O.B.G / Season Evolution'),
    ('Collection', 'The Collection'),
    ('Perfect',    'The Perfect Collection'),
    ('Extra',      'Extra'),
    ('Premiere',   'The Premiere'),
    ('PREX',       'The Prex'),
    ('Rebirth',    'The Rebirth'),
    ('Premiere 2', 'The Premiere 2'),
    ('PREX 2',     'The Prex 2'),
    ('Premiere 3', 'The Premiere 3'),
    ('PREX 3',     'The Prex 3');

CREATE TEMP TABLE _prex2_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
INSERT INTO _prex2_version
SELECT r.key, v.versionId
FROM _prex2_release r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _prex2_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM _prex2_version p JOIN version v USING (versionId) WHERE p.key = 'Premiere 3'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

CREATE TEMP TABLE _prex2_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, artistTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpmMin REAL NOT NULL, bpmMax REAL NOT NULL, debut TEXT NOT NULL
);
-- Bonaccia uses the nominal 152 from LNAXO, not a 76–152 range.
INSERT INTO _prex2_track VALUES
    ('113', 'I Want U',              'Drunken Tiger',  'K-POP',      87,    87,   '1st'),
    ('207', 'I-yah!',                'H.O.T.',         'K-POP',      86,    86,   '2nd'),
    ('214', 'Fever',                 'Cho PD',         'K-POP',     110,   110,   '2nd'),
    ('410', 'First Love',            'Clon',           'K-POP',     142.9, 142.9, 'SE'),
    ('506', 'I Will Accept You',     'Park Ji Yoon',   'K-POP',      99,    99,   'Perfect'),
    ('509', 'I Know',                'Taiji Boys',     'K-POP',     109.7, 109.7, 'Perfect'),
    ('510', 'My Fantasy',            'Taiji Boys',     'K-POP',     126.1, 126.1, 'Perfect'),
    ('511', 'Unforgettable Memory',  'Taiji Boys',     'K-POP',     104.9, 104.9, 'Perfect'),
    ('512', 'Hayuga',                'Taiji Boys',     'K-POP',     104.7, 104.7, 'Perfect'),
    ('513', 'Certain Victory',       'Taiji Boys',     'K-POP',     176.2, 176.2, 'Perfect'),
    ('514', 'Ultramania',            'Seo Taiji',      'K-POP',      83,    83,   'Perfect'),
    ('515', 'Bonaccia',              'Nazca',          'K-POP',     152,   152,   'Perfect'),
    ('722', 'Zzanga',                'Kim Gun Mo',     'K-POP',      54,   108,   'Rebirth'),
    ('723', 'A Prison Without Bars', 'Park Jin Young', 'K-POP',     120.2, 120.2, 'Rebirth'),
    ('724', 'A Whistle',             'C.B. Mass',      'K-POP',     109,   109,   'Rebirth'),
    ('725', 'Gentleman Quality',     'C.B. Mass',      'K-POP',     104,   104,   'Rebirth'),
    ('726', 'Run Away',              'To-Ya',          'K-POP',     127.5, 127.5, 'Rebirth'),
    ('727', 'Swing Baby',            'Park Jin Young', 'K-POP',     100,   100,   'Rebirth'),
    ('728', 'Temptation',            'Harisu',         'K-POP',     136.9, 136.9, 'Rebirth'),
    ('729', 'Y',                     'Kim Gun Mo',     'K-POP',      95,    95,   'Rebirth'),
    ('731', 'Let''s Boogie',         'Turtles',        'K-POP',     109,   109,   'Rebirth'),
    ('732', 'My Best Day is Gone',   'Can',            'K-POP',     115.8, 115.8, 'Rebirth'),
    ('901', 'Flower of Night',       'People Crew',    'K-POP',     120.9, 120.9, 'Extra'),
    ('903', 'Move Your Head',        'Tin Tin Five',   'K-POP',     143,   143,   'Extra'),
    ('904', 'Trash Man',             'N.EX.T',         'K-POP',     174.6, 174.6, 'Extra'),
    ('905', 'Funky Jockey',          'B.O.K',          'K-POP',     116.9, 116.9, 'Extra'),
    ('907', 'Big Money',             'X-Teen',         'K-POP',     109.9, 109.9, 'Extra'),
    ('908', 'Wayo Wayo',             'O.P.P.A',        'K-POP',     148,   148,   'Extra'),
    ('912', 'Holiday',               'F2 Original',    'ORIGINAL',  190,   190,   'Extra'),
    ('914', 'Wish You Could Find',   'Yu Seung Jun',   'K-POP',     118,   118,   'Extra'),
    ('917', 'Out of the Ring',       'Deux',           'K-POP',     115,   115,   'Extra'),
    ('918', 'Blind Faith',           'O-24',           'K-POP',      96,    96,   'Extra'),
    ('920', 'Ferry Boat',            'DJ DOC',         'K-POP',     135,   135,   'Extra');

CREATE TEMP TABLE _prex2_title(code TEXT PRIMARY KEY, koreanTitle TEXT NOT NULL);
INSERT INTO _prex2_title VALUES
    ('113', '난 널 원해'),
    ('207', '아이야'),
    ('214', '피버'),
    ('410', '초련'),
    ('506', '성인식'),
    ('509', '난 알아요'),
    ('510', '환상속의 그대'),
    ('511', '우리들만의 추억'),
    ('512', '하여가'),
    ('513', '필승'),
    ('514', '울트라맨이야'),
    ('515', '보나세야'),
    ('722', '짱가'),
    ('723', '창살 없는 감옥'),
    ('724', '휘파람'),
    ('725', '젠틀맨 퀄리티'),
    ('726', '런 어웨이'),
    ('727', '스윙 베이비'),
    ('728', '템테이션'),
    ('729', '와이'),
    ('731', '렛츠 부기'),
    ('732', '내 생에 봄날은'),
    ('901', '야화'),
    ('903', '머리 치워 머리'),
    ('904', '나는 쓰레기야'),
    ('905', '펑키 쟈키'),
    ('907', '빅 머니'),
    ('908', '와요와요'),
    ('909', '자책'),
    ('912', '홀리데이'),
    ('914', '찾길 바래'),
    ('917', '굴레를 벗어나'),
    ('918', '블라인드 페이스'),
    ('920', '뱃놀이');

CREATE TEMP TABLE _prex2_history(
    code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    PRIMARY KEY (code, versionKey)
);
INSERT INTO _prex2_history SELECT code, debut, 'INSERT' FROM _prex2_track;
INSERT INTO _prex2_history VALUES
    ('113', '2nd',        'DELETE'),
    ('113', 'Collection', 'REVIVE'),
    ('113', 'Premiere 2', 'REVIVE'),
    ('207', 'OBG',        'DELETE'),
    ('207', 'Collection', 'REVIVE'),
    ('207', 'PREX 2',     'REVIVE'),
    ('214', 'OBG',        'DELETE'),
    ('214', 'Collection', 'REVIVE'),
    ('214', 'Premiere 2', 'REVIVE'),
    ('410', 'Extra',      'DELETE'),
    ('410', 'Premiere',   'REVIVE'),
    ('410', 'Premiere 2', 'REVIVE'),
    ('506', 'PREX 2',     'REVIVE'),
    ('509', 'PREX 2',     'REVIVE'),
    ('510', 'PREX 2',     'REVIVE'),
    ('511', 'PREX 2',     'REVIVE'),
    ('512', 'PREX 2',     'REVIVE'),
    ('513', 'PREX 2',     'REVIVE'),
    ('514', 'PREX 2',     'REVIVE'),
    ('515', 'Premiere 2', 'REVIVE');
INSERT INTO _prex2_history
SELECT code, 'Premiere', 'DELETE' FROM _prex2_track WHERE debut = 'Extra'
UNION ALL
SELECT code, 'PREX', 'REVIVE' FROM _prex2_track WHERE debut = 'Extra'
UNION ALL
SELECT code, 'Rebirth', 'DELETE' FROM _prex2_track WHERE debut <> 'Rebirth'
UNION ALL
SELECT code, 'PREX 2', 'REVIVE' FROM _prex2_track WHERE debut = 'Extra'
UNION ALL
SELECT code, 'Premiere 3', 'DELETE' FROM _prex2_track;

CREATE TEMP TABLE _prex2_levels(
    code TEXT PRIMARY KEY, normal TEXT, hard TEXT, crazy TEXT, doubleLevel TEXT, earlyHalfDouble TEXT
);
INSERT INTO _prex2_levels VALUES
    ('113', '02', NULL, NULL, '02', NULL),
    ('207', NULL, '04', NULL, '04', NULL),
    ('214', '03', '06', NULL, '06', NULL),
    ('410', '04', '08', '07', '07', NULL),
    ('506', '02', '03', NULL, '04', NULL),
    ('509', '01', '02', '03', '04', NULL),
    ('510', '03', '03', '03', '03', NULL),
    ('511', '02', '04', '08', '03', NULL),
    ('512', '03', '04', '07', '05', NULL),
    ('513', '04', '04', '05', '05', NULL),
    ('514', '02', '03', '07', '03', NULL),
    ('515', '02', '04', '04', '01', NULL),
    ('722', '02', '06', '04', '05', '04'),
    ('723', '03', '04', '05', '04', '05'),
    ('724', '03', '03', '03', '04', '04'),
    ('725', '04', '04', '06', '05', '05'),
    ('726', '04', '05', '03', '05', '04'),
    ('727', '02', '04', '09', '03', '03'),
    ('728', '02', '05', '03', '05', '05'),
    ('729', '01', '03', '07', '03', '05'),
    ('731', '02', '06', '07', '05', '04'),
    ('732', '04', '04', '08', '04', '03'),
    ('901', '03', '05', NULL, '05', NULL),
    ('903', '05', '06', NULL, '06', NULL),
    ('904', NULL, NULL, '08', NULL, NULL),
    ('905', '04', '06', NULL, '06', NULL),
    ('907', '05', '05', NULL, '04', NULL),
    ('908', '04', '06', NULL, '04', NULL),
    ('912', NULL, NULL, '09', '09', NULL),
    ('914', '03', '05', NULL, '06', NULL),
    ('917', '02', '04', NULL, '04', NULL),
    ('918', '04', '05', NULL, '05', NULL),
    ('920', '05', '05', NULL, '05', NULL);

CREATE TEMP TABLE _prex2_slot(key TEXT PRIMARY KEY, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL);
INSERT INTO _prex2_slot VALUES
    ('N',  'NORMAL',      'Single'),
    ('H',  'HARD',        'Single'),
    ('C',  'CRAZY',       'Single'),
    ('D',  'DOUBLE',      'Double'),
    ('HD', 'HALF-DOUBLE', 'Half-Double');

-- The Extra menu uses Expert tiers. Store the tier as the rating, without a chart label.
CREATE TEMP TABLE _prex2_expert(
    code TEXT NOT NULL, slot TEXT NOT NULL, extraLevel TEXT NOT NULL,
    nextVersionKey TEXT, nextLevel TEXT, PRIMARY KEY (code, slot)
);
INSERT INTO _prex2_expert VALUES
    ('511', 'C',  '02', 'Premiere', '08'),
    ('511', 'XD', '02', NULL,       NULL),
    ('904', 'C',  '05', 'PREX',     '03'),
    ('904', 'XD', '05', NULL,       NULL),
    ('912', 'C',  '05', 'PREX',     '04'),
    ('912', 'D',  '05', 'PREX',     '04');

INSERT INTO label (labelId, internalTitle, sortOrder, description)
SELECT max(labelId) + 1, 'DOUBLE', max(sortOrder) + 1, 'Double in the PREX 2 arcade menu.'
FROM label;

-- Snapshot the inherited state before changing PREX 2; use the actual
-- Premiere 3 events to keep all continuing charts and their metadata intact.
CREATE TEMP TABLE _prex2_active AS
WITH chartEvents AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle, cv.internalDescription,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _prex2_chain p USING (versionId) JOIN operation o USING (operationId)
    WHERE p.depth > 0
), songEvents AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _prex2_chain p USING (versionId) JOIN operation o USING (operationId)
    WHERE p.depth > 0
), ratings AS (
    SELECT rv.chartId, rv.chartRatingId,
           row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _prex2_chain p USING (versionId) WHERE p.depth > 0
)
SELECT c.chartId, g.gameIdentifier AS code, e.internalDescription,
       r.chartRatingId, m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
FROM chartEvents e JOIN chart c USING (chartId) JOIN songGameIdentifier g USING (songId)
JOIN songEvents s ON s.songId = c.songId AND s.distance = 1 AND s.operationTitle <> 'DELETE'
LEFT JOIN ratings q ON q.chartId = c.chartId AND q.distance = 1
LEFT JOIN chartRating r USING (chartRatingId, chartId)
LEFT JOIN mode m USING (modeId) LEFT JOIN difficulty d USING (difficultyId)
WHERE e.distance = 1 AND e.operationTitle <> 'DELETE';

CREATE TEMP TABLE _prex2_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _prex2_track t JOIN cut c ON c.internalTitle = 'Arcade'
JOIN category cat ON cat.internalTitle = t.categoryTitle JOIN _prex2_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.artistTitle), t.artistTitle
FROM (SELECT DISTINCT artistTitle FROM _prex2_track) t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.artistTitle));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _prex2_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, 0, ''
FROM _prex2_song_ids t JOIN artist a ON lower(a.internalTitle) = lower(t.artistTitle);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _prex2_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _prex2_song_ids t JOIN songGameIdentifier g USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _prex2_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _prex2_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpmMin, bpmMax
FROM _prex2_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _prex2_song_ids t JOIN songBpm b USING (songId);

CREATE TEMP VIEW _prex2_titles AS
SELECT songId, 'English' AS languageTitle, title, debutVersionId AS versionId FROM _prex2_song_ids
UNION ALL
SELECT s.songId, 'Korean', t.koreanTitle, s.debutVersionId FROM _prex2_song_ids s JOIN _prex2_title t USING (code)
UNION ALL
SELECT g.songId, 'Korean', t.koreanTitle, v.versionId
FROM _prex2_title t JOIN songGameIdentifier g ON g.gameIdentifier = t.code
JOIN _prex2_version v ON v.key = 'PREX 2' WHERE t.code = '909'
UNION ALL
SELECT g.songId, 'English', 'Lazenski Can Can', v.versionId
FROM songGameIdentifier g JOIN _prex2_version v ON v.key = 'PREX 2'
WHERE g.gameIdentifier = '913';

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.songId, t.languageTitle), t.songId, l.languageId, t.title
FROM _prex2_titles t JOIN language l ON l.internalTitle = t.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT s.songTitleId, t.songId, s.languageId, t.versionId
FROM _prex2_titles t JOIN language l ON l.internalTitle = t.languageTitle
JOIN songTitle s ON s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title;

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code), songId,
       '/img/card/' || CASE WHEN code IN ('113', '207', '214', '410') THEN 'PREX2_' ELSE '' END || code || '.png', 0
FROM _prex2_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _prex2_song_ids t JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, NULL
FROM _prex2_history h JOIN _prex2_song_ids t USING (code)
JOIN _prex2_version v ON v.key = h.versionKey JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _prex2_chart_ids AS
WITH observed AS (
    SELECT t.songId, s.code, k.key AS slot, k.modeTitle, k.labelTitle,
           coalesce(v.versionId, t.debutVersionId) AS debutVersionId,
           CASE k.key WHEN 'N' THEN s.normal WHEN 'H' THEN s.hard WHEN 'C' THEN s.crazy
                      WHEN 'D' THEN s.doubleLevel WHEN 'HD' THEN s.earlyHalfDouble END AS difficultyTitle
    FROM _prex2_levels s JOIN _prex2_song_ids t USING (code) CROSS JOIN _prex2_slot k
    -- Extra is the earliest confirmed Normal slot for Fever.
    LEFT JOIN _prex2_version v ON v.key = 'Extra' AND s.code = '214' AND k.key = 'N'
    UNION ALL
    SELECT t.songId, e.code, e.slot, 'Double', NULL, v.versionId, e.extraLevel
    FROM _prex2_expert e JOIN _prex2_song_ids t USING (code)
    JOIN _prex2_version v ON v.key = 'Extra'
    WHERE e.slot = 'XD'
    UNION ALL
    -- The archive confirms C5; continuity with the Premiere 3 pattern is unverified.
    SELECT g.songId, '916', 'C', 'Single', 'CRAZY', v.versionId, '05'
    FROM songGameIdentifier g JOIN _prex2_version v ON v.key = 'PREX 2'
    WHERE g.gameIdentifier = '916'
)
SELECT *, (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY code, slot) AS chartId
FROM observed WHERE difficultyTitle IS NOT NULL;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _prex2_chart_ids;

INSERT INTO stepmaker (stepmakerId, internalTitle)
SELECT max(stepmakerId) + 1, '이윤표' FROM stepmaker;

WITH named(code, slot, stepmakerTitle) AS (
    VALUES
        ('511', 'C', '이윤표'),
        ('512', 'C', '이윤표')
)
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _prex2_chart_ids c LEFT JOIN named n USING (code, slot)
-- ANDAMIRO is either credited directly (Expert charts) or used as the fallback.
JOIN stepmaker s ON s.internalTitle = coalesce(n.stepmakerTitle, 'ANDAMIRO');

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId,
       CASE WHEN v.key = 'Extra' AND e.code IS NOT NULL THEN 'Available in eXtra eXpert mode.' END
FROM _prex2_chart_ids c JOIN _prex2_history h USING (code)
JOIN _prex2_version v ON v.key = h.versionKey JOIN operation o ON o.internalTitle = h.operationTitle
JOIN _prex2_chain event ON event.versionId = v.versionId
JOIN _prex2_chain debut ON debut.versionId = c.debutVersionId
LEFT JOIN _prex2_expert e USING (code, slot)
WHERE c.slot NOT IN ('HD', 'XD') AND event.depth <= debut.depth
UNION ALL
SELECT c.chartId, c.debutVersionId, o.operationId, NULL
FROM _prex2_chart_ids c JOIN operation o ON o.internalTitle = 'INSERT'
WHERE c.code = '214' AND c.slot = 'N'
UNION ALL
-- 511 switches mode in Extra but is still the same Single. Other ordinary Crazy slots are absent.
SELECT c.chartId, v.versionId, o.operationId,
       CASE WHEN c.code = '511' AND v.key = 'Extra' THEN 'Available in eXtra eXpert mode.' END
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key IN ('Extra', 'Premiere')
JOIN operation o ON o.internalTitle = CASE WHEN c.code = '511' THEN 'EXISTS'
                                         WHEN v.key = 'Extra' THEN 'DELETE' ELSE 'REVIVE' END
WHERE c.code BETWEEN '509' AND '515' AND c.slot = 'C'
UNION ALL
-- The Expert-only Doubles are not the ordinary Double charts in later mixes.
SELECT c.chartId, v.versionId, o.operationId,
       CASE WHEN v.key = 'Extra' THEN 'Available in eXtra eXpert mode.' END
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key IN ('Extra', 'Premiere')
JOIN operation o ON o.internalTitle = CASE WHEN v.key = 'Extra' THEN 'INSERT' ELSE 'DELETE' END
WHERE c.slot = 'XD'
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key IN ('Rebirth', 'PREX 2')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Rebirth' THEN 'INSERT' ELSE 'DELETE' END
WHERE c.slot = 'HD'
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key IN ('PREX 2', 'Premiere 3')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'PREX 2' THEN 'INSERT' ELSE 'DELETE' END
WHERE c.code = '916';

CREATE TEMP TABLE _prex2_rating_fix AS
WITH fixes(code, modeTitle, oldLevel, newLevel) AS (
    VALUES
        ('910', 'Double', '03', '04'),
        ('915', 'Single', '05', '06'),
        ('915', 'Double', '09', '06'),
        ('916', 'Double', '07', '06'),
        ('919', 'Double', '04', '05'),
        ('922', 'Double', '10', '07')
)
SELECT c.chartId, f.modeTitle, f.newLevel, c.chartRatingId AS previousRatingId
FROM fixes f JOIN _prex2_active c ON c.code = f.code AND c.modeTitle = f.modeTitle
                                AND c.difficultyTitle = f.oldLevel
UNION ALL
SELECT c.chartId, 'Single', '06', NULL
FROM _prex2_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
WHERE c.code = '212' AND l.internalTitle = 'HARD' AND c.chartRatingId IS NULL;

CREATE TEMP VIEW _prex2_ratings AS
WITH earlyDouble(code, level) AS (
    VALUES
        ('907', '05'),
        ('908', '05'),
        ('914', '05'),
        ('920', '06')
)
SELECT c.chartId, c.modeTitle,
       coalesce(d.level, CASE WHEN v.key = 'Extra' THEN e.extraLevel END, c.difficultyTitle) AS level,
       c.debutVersionId AS versionId
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.versionId = c.debutVersionId
LEFT JOIN earlyDouble d ON d.code = c.code AND c.slot = 'D'
LEFT JOIN _prex2_expert e USING (code, slot)
UNION
SELECT c.chartId, c.modeTitle, c.difficultyTitle, v.versionId
FROM _prex2_chart_ids c LEFT JOIN earlyDouble d ON d.code = c.code AND c.slot = 'D'
LEFT JOIN _prex2_expert e USING (code, slot)
JOIN _prex2_version v ON v.key = 'PREX 2'
WHERE d.code IS NOT NULL OR e.nextVersionKey = 'PREX'
UNION
SELECT c.chartId, c.modeTitle, e.extraLevel, v.versionId
FROM _prex2_chart_ids c JOIN _prex2_expert e USING (code, slot)
JOIN _prex2_version v ON v.key = 'Extra'
WHERE e.nextVersionKey = 'Premiere'
UNION
SELECT c.chartId, c.modeTitle, e.nextLevel, v.versionId
FROM _prex2_chart_ids c JOIN _prex2_expert e USING (code, slot)
JOIN _prex2_version v ON v.key = e.nextVersionKey
UNION
-- LNAXO specifically lists Double 3 in Extra; Premiere restores Double 4.
SELECT c.chartId, c.modeTitle, CASE WHEN v.key = 'Extra' THEN '03' ELSE c.difficultyTitle END, v.versionId
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key IN ('Extra', 'Premiere')
WHERE c.code = '506' AND c.slot = 'D'
UNION
SELECT f.chartId, f.modeTitle, f.newLevel, v.versionId
FROM _prex2_rating_fix f JOIN _prex2_version v ON v.key = 'PREX 2';

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY r.chartId, m.modeId, d.difficultyId), r.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, level FROM _prex2_ratings) r
JOIN mode m ON m.internalTitle = r.modeTitle JOIN difficulty d ON d.internalTitle = r.level
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating old WHERE old.chartId = r.chartId AND old.modeId = m.modeId AND old.difficultyId = d.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT f.previousRatingId, f.chartId, v.versionId
FROM _prex2_rating_fix f JOIN _prex2_version v ON v.key = 'Premiere 3'
WHERE f.previousRatingId IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM chartRatingVersion r WHERE r.chartId = f.chartId AND r.versionId = v.versionId
);

DELETE FROM chartRatingVersion
WHERE versionId = (SELECT versionId FROM _prex2_version WHERE key = 'PREX 2')
  AND chartId IN (SELECT chartId FROM _prex2_rating_fix);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, c.versionId
FROM _prex2_ratings c JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = c.level
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

-- Drop inherited Half-Double from PREX 2, including both Vook records.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, c.internalDescription
FROM _prex2_active c JOIN _prex2_version v ON v.key = 'Premiere 3'
JOIN operation o ON o.internalTitle = 'REVIVE'
WHERE c.modeTitle = 'Half-Double' AND NOT EXISTS (
    SELECT 1 FROM chartVersion e WHERE e.chartId = c.chartId AND e.versionId = v.versionId
);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex2_active c JOIN _prex2_version v ON v.key = 'PREX 2'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE c.modeTitle = 'Half-Double';

CREATE TEMP VIEW _prex2_tags AS
SELECT c.chartId, CASE WHEN c.code = '113' AND c.slot = 'N' THEN 'EASY' ELSE c.labelTitle END AS labelTitle,
       coalesce(p.versionId, c.debutVersionId) AS versionId, 'INSERT' AS operationTitle
FROM _prex2_chart_ids c LEFT JOIN _prex2_expert e USING (code, slot)
LEFT JOIN _prex2_version p ON p.key = CASE WHEN e.nextVersionKey = 'PREX' THEN 'PREX'
                                         WHEN c.slot = 'D' THEN 'PREX 2' END
WHERE c.labelTitle IS NOT NULL
UNION
SELECT c.chartId, t.labelTitle, v.versionId, t.operationTitle
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key = 'Extra'
CROSS JOIN (SELECT 'EASY' AS labelTitle, 'DELETE' AS operationTitle UNION ALL SELECT 'NORMAL', 'INSERT') t
WHERE c.code = '113' AND c.slot = 'N'
UNION
SELECT c.chartId, 'CRAZY', v.versionId, CASE WHEN v.key = 'Extra' THEN 'DELETE' ELSE 'INSERT' END
FROM _prex2_chart_ids c JOIN _prex2_version v ON v.key IN ('Extra', 'Premiere')
WHERE c.code BETWEEN '509' AND '515' AND c.slot = 'C'
UNION
SELECT c.chartId, 'DOUBLE', v.versionId, 'INSERT'
FROM _prex2_active c JOIN _prex2_version v ON v.key = 'PREX 2' WHERE c.modeTitle = 'Double'
UNION
SELECT c.chartId, 'CRAZY', v.versionId, 'INSERT'
FROM _prex2_active c JOIN _prex2_version v ON v.key = 'PREX 2'
WHERE c.code = '516' AND c.modeTitle = 'Single' AND c.difficultyTitle = '09';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, l.labelId),
       t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _prex2_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _prex2_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN operation o ON o.internalTitle = t.operationTitle
UNION ALL
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _prex2_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN _prex2_version v ON v.key = 'Premiere 3' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE t.labelTitle = 'DOUBLE';

CREATE TEMP TABLE _prex2_freestyle AS
WITH inherited AS (
    SELECT cl.chartLabelId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _prex2_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _prex2_chain p USING (versionId)
    JOIN operation o USING (operationId)
    WHERE c.modeTitle = 'Double' AND l.internalTitle = 'FREESTYLE' AND p.depth > 0
)
SELECT chartLabelId FROM inherited WHERE distance = 1 AND operationTitle <> 'DELETE';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT f.chartLabelId, v.versionId, o.operationId, NULL
FROM _prex2_freestyle f JOIN _prex2_version v ON v.key = 'Premiere 3'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabelVersion lv WHERE lv.chartLabelId = f.chartLabelId AND lv.versionId = v.versionId
);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT f.chartLabelId, v.versionId, o.operationId, NULL
FROM _prex2_freestyle f JOIN _prex2_version v ON v.key = 'PREX 2'
JOIN operation o ON o.internalTitle = 'DELETE';

-- Reuse existing Korean titles and the existing Can Can BPM and card.
WITH titles(code, languageTitle, sourceKey) AS (
    VALUES
        ('318', 'Korean',  'Premiere 3'),
        ('414', 'Korean',  'PREX 3'),
        ('906', 'Korean',  'PREX 3'),
        ('913', 'Korean', 'PREX 3')
)
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM titles s JOIN songGameIdentifier g ON g.gameIdentifier = s.code
JOIN songTitleVersion t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = s.languageTitle
JOIN _prex2_version x ON x.key = s.sourceKey AND x.versionId = t.versionId
JOIN _prex2_version v ON v.key = 'PREX 2';

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songBpmVersion b JOIN songGameIdentifier g USING (songId)
JOIN _prex2_version x ON x.key = 'PREX 3' AND x.versionId = b.versionId
JOIN _prex2_version v ON v.key = 'PREX 2'
WHERE g.gameIdentifier = '913';

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _prex2_version v ON v.key = 'PREX 2' JOIN operation o ON o.internalTitle = 'INSERT'
WHERE g.gameIdentifier = '913' AND c.path = '/img/card/913.png';

DROP TABLE _prex2_freestyle;
DROP VIEW _prex2_tags;
DROP VIEW _prex2_ratings;
DROP TABLE _prex2_rating_fix;
DROP TABLE _prex2_chart_ids;
DROP VIEW _prex2_titles;
DROP TABLE _prex2_song_ids;
DROP TABLE _prex2_active;
DROP TABLE _prex2_expert;
DROP TABLE _prex2_slot;
DROP TABLE _prex2_levels;
DROP TABLE _prex2_history;
DROP TABLE _prex2_title;
DROP TABLE _prex2_track;
DROP TABLE _prex2_chain;
DROP TABLE _prex2_version;
DROP TABLE _prex2_release;

COMMIT;
