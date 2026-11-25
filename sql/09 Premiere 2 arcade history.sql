-- Iteration 09: complete the arcade Premiere 2 catalog after 00–08.
-- Release table: https://yuuto.kr/w/펌프_잇_업_THE_PREMIERE_2/수록곡
-- Mix appearances: https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Early charts: https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- LNAXO's guide: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- Premiere 2 Easy and Full Double menus: https://youtu.be/Rs_lN5faydg and https://youtu.be/pf0Z3_aNNgg
-- Division: https://youtu.be/je58tzBdMds?t=20 and https://youtu.be/gx3B8_ryB1w?t=20
-- Top City in the Division carousel: https://youtu.be/V6xBCYEbHJY?t=0 and https://youtu.be/BYYeokMGuOs?t=0
-- Go Away! in the Division carousel: https://youtu.be/je58tzBdMds?t=23
-- Separation With Her Crazy 5: https://youtu.be/V4aG65nRVKo?t=28
-- Curiosity Hard 4 in 2nd, Hard 2 in The Collection:
-- https://yuuto.kr/w/펌프_잇_업_The_2nd_Dance_Floor/수록곡
-- https://yuuto.kr/w/펌프_잇_업_The_Collection/수록곡
-- Early Easy ratings: https://yuuto.kr/w/펌프_잇_업_The_O.B.G._-Season_Evolution-/수록곡
-- The Rap: Act 2 in 2nd: https://youtu.be/KRgjTJEo85E?t=55
-- 1st stage menus: https://yuuto.kr/w/펌프_잇_업_The_1st_Dance_Floor/수록곡
-- 129.85 BPM for 114: https://youtu.be/FASwMP9_RHk?t=2 and https://youtu.be/zhRcjfFsy1U?t=2
-- Apply once after 08: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _prem2_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL);
INSERT INTO _prem2_release VALUES
    ('1st',        'The 1st Dance Floor'),
    ('2nd',        '2nd Ultimate Remix'),
    ('OBG',        '3rd O.B.G'),
    ('SE',         'The O.B.G / Season Evolution'),
    ('Collection', 'The Collection'),
    ('Extra',      'Extra'),
    ('Premiere',   'The Premiere'),
    ('Rebirth',    'The Rebirth'),
    ('Premiere 2', 'The Premiere 2'),
    ('PREX 2',     'The Prex 2');

CREATE TEMP TABLE _prem2_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
INSERT INTO _prem2_version
SELECT r.key, v.versionId
FROM _prem2_release r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _prem2_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM _prem2_version p JOIN version v USING (versionId) WHERE p.key = 'Premiere 2'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

CREATE TEMP TABLE _prem2_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, artistTitle TEXT NOT NULL, categoryTitle TEXT NOT NULL,
    bpm REAL NOT NULL, debut TEXT NOT NULL, card TEXT NOT NULL
);
INSERT INTO _prem2_track VALUES
    ('105', 'Black Cat',                'Turbo',           'K-POP',    150,    '1st', 'PREMIERE2_105.png'),
    ('106', 'Pom Pom Pom',              'Sechskies',       'K-POP',    150,    '1st', 'PREMIERE2_106.png'),
    ('107', 'The Rap: Act 2',           'Honey Family',    'K-POP',     90,    '1st', 'PREMIERE2_107.png'),
    ('110', 'What Do U Really Want?',   'Monocrome',       'K-POP',    112.12, '1st', 'PREMIERE2_110.png'),
    ('114', 'I Don''t Know Anything',   'Uhm Jung Hwa',    'K-POP',    129.85, '1st', 'PREMIERE2_114.png'),
    ('115', 'No Particular Reason',     'Park Mee Kyung',  'K-POP',    133,    '1st', 'PREMIERE2_115.png'),
    ('201', 'Creamy Skinny',            'BanYa',           'ORIGINAL',  85.9,  '2nd', 'PREMIERE2_201.png'),
    ('206', 'Rewind',                   'Lee Kang Shin',   'K-POP',    125.6,  '2nd', 'PREMIERE2_206.png'),
    ('215', 'Curiosity',                'Hans Band',       'K-POP',    137,    '2nd', 'PREMIERE2_215.png'),
    ('216', 'Love',                     'Click-B',         'K-POP',    140,    '2nd', 'PREMIERE2_216.png'),
    ('316', 'Separation With Her',      'Kim Hyun Jung',   'K-POP',    141,    'OBG', '316.png'),
    ('317', 'Puyo Puyo',                'U.P.',            'K-POP',    140,    'OBG', '317.png'),
    ('319', 'Time to Say Goodbye',      'So Chan Hwui',    'K-POP',    132,    'OBG', '319.png'),
    ('321', 'OK? OK!',                  'DJ DOC',          'K-POP',    130,    'OBG', '321.png'),
    ('406', 'Sad Salsa',                'Baek Ji Young',   'K-POP',    125,    'SE',  'PREMIERE2_406.png'),
    ('407', 'Summer of Love',           'Roo''Ra',         'K-POP',    125,    'SE',  'PREMIERE2_407.png'),
    ('409', 'Man & Woman',              'Cool',            'K-POP',    172.1,  'SE',  '409.png'),
    ('412', 'Disco Bus',                'Kim Hyun Jung',   'K-POP',    120.1,  'SE',  'PREMIERE2_412.png');

CREATE TEMP TABLE _prem2_title(code TEXT PRIMARY KEY, koreanTitle TEXT NOT NULL);
INSERT INTO _prem2_title VALUES
    ('105', '검은 고양이'),
    ('106', '폼생폼사'),
    ('107', '랩교 2막'),
    ('110', '니가 진짜로 원하는 게 뭐야'),
    ('111', '증오'),
    ('114', '몰라'),
    ('115', '이유 같지 않은 이유'),
    ('201', '크리미 스키니'),
    ('206', '리와인드'),
    ('215', '호기심'),
    ('216', '잊혀진 사랑'),
    ('304', '님과 함께'),
    ('305', '서울구경'),
    ('316', '그녀와의 이별'),
    ('317', '뿌요뿌요'),
    ('318', '우리는'),
    ('319', '헤어지는 기회'),
    ('321', '미녀와 야수'),
    ('406', '새드 살사'),
    ('407', '썸머 오브 러브'),
    ('409', '해석남녀'),
    ('412', '디스코 버스'),
    ('413', '뛰어봐'),
    ('414', '런 투 유');

CREATE TEMP TABLE _prem2_history(
    code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    PRIMARY KEY (code, versionKey)
);
INSERT INTO _prem2_history
SELECT code, debut, 'INSERT' FROM _prem2_track
UNION ALL
SELECT code, '2nd', 'DELETE' FROM _prem2_track WHERE debut = '1st' AND code <> '107'
UNION ALL
SELECT code, 'OBG', 'DELETE' FROM _prem2_track WHERE debut = '2nd' OR code = '107'
UNION ALL
SELECT code, 'Collection', 'REVIVE' FROM _prem2_track WHERE debut IN ('1st', '2nd')
UNION ALL
SELECT code, 'Extra', 'DELETE' FROM _prem2_track
UNION ALL
SELECT code, 'Premiere', 'REVIVE' FROM _prem2_track
UNION ALL
SELECT code, 'Rebirth', 'DELETE' FROM _prem2_track
UNION ALL
SELECT code, 'Premiere 2', 'REVIVE' FROM _prem2_track
UNION ALL
SELECT code, 'PREX 2', 'DELETE' FROM _prem2_track;

CREATE TEMP TABLE _prem2_levels(code TEXT PRIMARY KEY, easy TEXT, hard TEXT, crazy TEXT, fullDouble TEXT);
INSERT INTO _prem2_levels VALUES
    ('105', NULL, '05', NULL, '05'),
    ('106', '01', '06', NULL, '05'),
    ('107', '02', NULL, NULL, NULL),
    ('110', '04', NULL, NULL, NULL),
    ('114', '03', NULL, NULL, '03'),
    ('115', '03', NULL, NULL, '04'),
    ('201', '02', NULL, NULL, '04'),
    ('206', '03', NULL, NULL, NULL),
    ('215', '02', '02', NULL, '03'),
    ('216', NULL, '05', NULL, NULL),
    ('316', NULL, '05', '05', '06'),
    ('317', '03', NULL, NULL, '04'),
    ('319', '03', '05', '05', NULL),
    ('321', '03', NULL, NULL, '05'),
    ('406', '04', '07', '08', '06'),
    ('407', '04', '05', '06', '07'),
    ('409', '04', '04', '04', '05'),
    ('412', '04', '05', '04', NULL);

CREATE TEMP TABLE _prem2_slot(key TEXT PRIMARY KEY, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL);
INSERT INTO _prem2_slot VALUES
    ('E',  'EASY',        'Single'),
    ('H',  'HARD',        'Single'),
    ('C',  'CRAZY',       'Single'),
    ('FD', 'FULL DOUBLE', 'Double');

-- One chart per verified Division selection, not one per Wild/Groove route.
-- These are arcade Premiere 2 observations, not a backfill of Rebirth.
CREATE TEMP TABLE _prem2_division(code TEXT PRIMARY KEY);
INSERT INTO _prem2_division VALUES
    ('701'),
    ('704'),
    ('708'),
    ('710'),
    ('711'),
    ('712'),
    ('713'),
    ('717'),
    ('718'),
    ('719'),
    ('720'),
    ('721'),
    ('722'),
    ('723'),
    ('725'),
    ('726'),
    ('730'),
    ('731'),
    ('732'),
    ('733'),
    ('734'),
    ('735'),
    ('736');

-- Snapshot the existing catalog without touching already-correct chart identities.
CREATE TEMP TABLE _prem2_active AS
WITH chartEvents AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle, cv.internalDescription,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _prem2_chain p USING (versionId) JOIN operation o USING (operationId)
), songEvents AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _prem2_chain p USING (versionId) JOIN operation o USING (operationId)
), ratings AS (
    SELECT rv.chartId, rv.chartRatingId,
           row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _prem2_chain p USING (versionId)
)
SELECT c.chartId, g.gameIdentifier AS code, e.internalDescription,
       m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
FROM chartEvents e JOIN chart c USING (chartId) JOIN songGameIdentifier g USING (songId)
JOIN songEvents s ON s.songId = c.songId AND s.distance = 1 AND s.operationTitle <> 'DELETE'
LEFT JOIN ratings q ON q.chartId = c.chartId AND q.distance = 1
LEFT JOIN chartRating r USING (chartRatingId, chartId)
LEFT JOIN mode m USING (modeId) LEFT JOIN difficulty d USING (difficultyId)
WHERE e.distance = 1 AND e.operationTitle <> 'DELETE';

CREATE TEMP TABLE _prem2_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _prem2_track t JOIN cut c ON c.internalTitle = 'Arcade'
JOIN category cat ON cat.internalTitle = t.categoryTitle JOIN _prem2_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.artistTitle), t.artistTitle
FROM (SELECT DISTINCT artistTitle FROM _prem2_track) t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.artistTitle));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _prem2_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, 0, ''
FROM _prem2_song_ids t JOIN artist a ON lower(a.internalTitle) = lower(t.artistTitle);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _prem2_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _prem2_song_ids t JOIN songGameIdentifier g USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _prem2_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _prem2_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _prem2_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _prem2_song_ids t JOIN songBpm b USING (songId)
UNION ALL
SELECT b.songBpmId, b.songId, v.versionId
FROM songGameIdentifier g JOIN songBpm b USING (songId) JOIN _prem2_version v ON v.key = 'Premiere 2'
WHERE (g.gameIdentifier = '304' AND b.bpmMin = 124 AND b.bpmMax = 124)
   OR (g.gameIdentifier = '305' AND b.bpmMin = 160 AND b.bpmMax = 160);

CREATE TEMP VIEW _prem2_titles AS
WITH english(code, title) AS (
    VALUES
        ('304', 'With My Lover'),
        ('305', 'An Interesting View')
)
SELECT songId, 'English' AS languageTitle, title, debutVersionId AS versionId FROM _prem2_song_ids
UNION ALL
SELECT g.songId, 'Korean', t.koreanTitle, coalesce(s.debutVersionId, v.versionId)
FROM _prem2_title t JOIN songGameIdentifier g ON g.gameIdentifier = t.code
LEFT JOIN _prem2_song_ids s USING (code)
JOIN _prem2_version v ON v.key = 'Premiere 2'
UNION ALL
SELECT g.songId, 'English', p.title, v.versionId
FROM english p
JOIN songGameIdentifier g ON g.gameIdentifier = p.code JOIN _prem2_version v ON v.key = 'Premiere 2';

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.songId, t.languageTitle),
       t.songId, l.languageId, t.title
FROM _prem2_titles t JOIN language l ON l.internalTitle = t.languageTitle
WHERE NOT EXISTS (SELECT 1 FROM songTitle s WHERE s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT s.songTitleId, t.songId, s.languageId, t.versionId
FROM _prem2_titles t JOIN language l ON l.internalTitle = t.languageTitle
JOIN songTitle s ON s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title;

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code), songId,
       '/img/card/' || card, 0
FROM _prem2_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _prem2_song_ids t JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _prem2_version v ON v.key IN ('Premiere 2', 'PREX 2')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Premiere 2' THEN 'INSERT' ELSE 'DELETE' END
WHERE g.gameIdentifier IN ('304', '305') AND c.path = '/img/card/' || g.gameIdentifier || '-revive.png';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, NULL
FROM _prem2_history h JOIN _prem2_song_ids t USING (code)
JOIN _prem2_version v ON v.key = h.versionKey JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _prem2_chart_ids AS
WITH observed AS (
    SELECT t.songId, t.code, k.key AS slot, k.modeTitle, k.labelTitle, t.debutVersionId,
           CASE k.key WHEN 'E' THEN s.easy WHEN 'H' THEN s.hard
                      WHEN 'C' THEN s.crazy WHEN 'FD' THEN s.fullDouble END AS difficultyTitle
    FROM _prem2_levels s JOIN _prem2_song_ids t USING (code) CROSS JOIN _prem2_slot k
    UNION ALL
    SELECT g.songId, d.code, 'DV', 'Single', NULL, v.versionId, '??'
    FROM _prem2_division d JOIN songGameIdentifier g ON g.gameIdentifier = d.code
    JOIN _prem2_version v ON v.key = 'Premiere 2'
)
SELECT *, (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY code, slot) AS chartId
FROM observed WHERE difficultyTitle IS NOT NULL;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _prem2_chart_ids;

-- Use ANDAMIRO as the fallback where no chart-specific author is confirmed.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _prem2_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prem2_chart_ids c JOIN _prem2_history h USING (code)
JOIN _prem2_version v ON v.key = h.versionKey JOIN operation o ON o.internalTitle = h.operationTitle
UNION ALL
SELECT c.chartId, v.versionId, o.operationId,
       CASE WHEN v.key = 'Premiere 2' THEN 'Available in Division mode.' END
FROM _prem2_chart_ids c JOIN _prem2_version v ON v.key IN ('Premiere 2', 'PREX 2')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Premiere 2' THEN 'INSERT' ELSE 'DELETE' END
WHERE c.slot = 'DV';

CREATE TEMP VIEW _prem2_ratings AS
WITH early(code, slot, difficultyTitle) AS (
    VALUES
        ('215', 'H', '04'),
        ('406', 'E', '03'),
        ('407', 'E', '03'),
        ('409', 'E', '05'),
        ('412', 'E', '03')
)
SELECT c.chartId, c.modeTitle, coalesce(e.difficultyTitle, c.difficultyTitle) AS difficultyTitle,
       c.debutVersionId AS versionId
FROM _prem2_chart_ids c LEFT JOIN early e USING (code, slot)
UNION ALL
SELECT c.chartId, c.modeTitle, c.difficultyTitle, v.versionId
FROM _prem2_chart_ids c JOIN early e USING (code, slot)
JOIN _prem2_version v ON v.key = 'Collection';

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId, d.difficultyId),
       c.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, difficultyTitle FROM _prem2_ratings) c
JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = c.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, c.versionId
FROM _prem2_ratings c JOIN chartRating r USING (chartId)
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = c.difficultyTitle
UNION ALL
SELECT r.chartRatingId, c.chartId, v.versionId
FROM _prem2_active c JOIN chartRating r USING (chartId)
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = '06'
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Single'
JOIN chartLabel cl USING (chartId) JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'HARD'
JOIN _prem2_version v ON v.key = 'Premiere 2'
WHERE c.code = '212' AND c.difficultyTitle IS NULL;

-- Both Vook charts have HD9 here. The Infinity copy is independent.
CREATE TEMP VIEW _prem2_excluded AS
SELECT c.chartId, c.code, c.internalDescription
FROM _prem2_active c
WHERE (c.code = '312' AND c.modeTitle = 'Single' AND c.difficultyTitle = '05')
   OR (c.code = '735' AND c.modeTitle = 'Half-Double' AND EXISTS (
       SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
       WHERE cl.chartId = c.chartId AND l.internalTitle = 'PREMIERE 2'
   ));

UPDATE chartVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
WHERE versionId = (SELECT versionId FROM _prem2_version WHERE key = 'Premiere 2')
  AND chartId IN (SELECT chartId FROM _prem2_excluded);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prem2_excluded c JOIN _prem2_version v ON v.key = 'Premiere 2'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT EXISTS (SELECT 1 FROM chartVersion cv WHERE cv.chartId = c.chartId AND cv.versionId = v.versionId)
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, c.internalDescription
FROM _prem2_excluded c JOIN _prem2_version v ON v.key = 'PREX 2'
JOIN operation o ON o.internalTitle = 'REVIVE'
WHERE c.code = '312';

CREATE TEMP TABLE _prem2_old_tags AS
WITH inherited AS (
    SELECT c.chartId, l.internalTitle AS labelTitle, o.internalTitle AS operationTitle, lv.internalDescription,
           row_number() OVER (PARTITION BY cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _prem2_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _prem2_chain p USING (versionId)
    JOIN operation o USING (operationId)
)
SELECT chartId, labelTitle, internalDescription
FROM inherited WHERE distance = 1 AND operationTitle <> 'DELETE';

CREATE TEMP VIEW _prem2_tag_fix AS
SELECT chartId, 'EASY' AS labelTitle, 'INSERT' AS operationTitle, NULL AS internalDescription
FROM _prem2_old_tags WHERE labelTitle = 'NORMAL'
UNION ALL
SELECT chartId, labelTitle, 'DELETE', internalDescription
FROM _prem2_old_tags WHERE labelTitle = 'NORMAL'
UNION ALL
SELECT c.chartId, 'FULL DOUBLE', 'INSERT', NULL
FROM _prem2_active c WHERE c.modeTitle = 'Double'
UNION ALL
SELECT t.chartId, t.labelTitle, 'DELETE', t.internalDescription
FROM _prem2_old_tags t JOIN _prem2_active c USING (chartId)
WHERE c.modeTitle = 'Double' AND t.labelTitle = 'FREESTYLE'
UNION ALL
SELECT c.chartId, 'CRAZY', 'INSERT', NULL
FROM _prem2_active c WHERE c.code = '516' AND c.modeTitle = 'Single' AND c.difficultyTitle = '09';

CREATE TEMP VIEW _prem2_tags AS
SELECT c.chartId, c.labelTitle, CASE WHEN c.slot = 'FD' THEN v.versionId ELSE c.debutVersionId END AS versionId,
       'INSERT' AS operationTitle, NULL AS internalDescription
FROM _prem2_chart_ids c JOIN _prem2_version v ON v.key = 'Premiere 2'
WHERE c.labelTitle IS NOT NULL
UNION ALL
-- In 1st the same Single was selectable in both Easy and Hard.
SELECT c.chartId, 'HARD', v.versionId, CASE v.key WHEN '1st' THEN 'INSERT' ELSE 'DELETE' END, NULL
FROM _prem2_chart_ids c JOIN _prem2_version v ON v.key IN ('1st', '2nd')
WHERE c.code IN ('110', '114', '115') AND c.slot = 'E'
UNION ALL
SELECT f.chartId, f.labelTitle, v.versionId, f.operationTitle, NULL
FROM _prem2_tag_fix f JOIN _prem2_version v ON v.key = 'Premiere 2'
UNION ALL
-- Restore what PREX 2 inherited before this patch unless it already has its own event.
SELECT f.chartId, f.labelTitle, v.versionId,
       CASE f.operationTitle WHEN 'INSERT' THEN 'DELETE' ELSE 'INSERT' END,
       f.internalDescription
FROM _prem2_tag_fix f JOIN _prem2_version v ON v.key = 'PREX 2'
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel cl JOIN label l USING (labelId) JOIN chartLabelVersion e USING (chartLabelId)
    WHERE cl.chartId = f.chartId AND l.internalTitle = f.labelTitle AND e.versionId = v.versionId
)
UNION ALL
SELECT c.chartId, 'FULL DOUBLE', v.versionId, 'DELETE', NULL
FROM _prem2_chart_ids c JOIN _prem2_version v ON v.key = 'PREX 2'
WHERE c.slot = 'FD';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, l.labelId),
       t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _prem2_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, t.internalDescription
FROM _prem2_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = t.chartId
JOIN operation o ON o.internalTitle = t.operationTitle;

DROP VIEW _prem2_tags;
DROP VIEW _prem2_tag_fix;
DROP TABLE _prem2_old_tags;
DROP VIEW _prem2_excluded;
DROP VIEW _prem2_ratings;
DROP TABLE _prem2_chart_ids;
DROP VIEW _prem2_titles;
DROP TABLE _prem2_song_ids;
DROP TABLE _prem2_active;
DROP TABLE _prem2_division;
DROP TABLE _prem2_slot;
DROP TABLE _prem2_levels;
DROP TABLE _prem2_history;
DROP TABLE _prem2_title;
DROP TABLE _prem2_track;
DROP TABLE _prem2_chain;
DROP TABLE _prem2_version;
DROP TABLE _prem2_release;

COMMIT;
