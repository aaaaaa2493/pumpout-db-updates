-- Iteration 14: complete the Korean arcade Perfect Collection catalog after 00–13.
-- Release table: https://yuuto.kr/w/펌프_잇_업_Perfect_Collection/수록곡
-- Arcade menus: https://youtu.be/BlaCnj42Eck?t=15, https://youtu.be/Qm_58Sx7Pc4
-- Another Truth's two Double slots: https://youtu.be/ZF5wZ7hmEVQ?t=55
-- Fever Normal: https://youtu.be/FbsUcPlKAOE?t=42
-- StageClear chart archive: https://web.archive.org/web/20060716060903id_/http://stageclear.net/data_pc.htm
-- Early ratings and appearances: https://web.archive.org/web/20060505231153id_/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200220213312id_/http://www.ph-online.net/html/ph_mixapplist.html
-- Remix identifiers and variants: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- Apply once after 13: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

-- DOUBLE is shared by multiple arcade releases.
UPDATE label
SET description = 'Double in the arcade menu.'
WHERE internalTitle = 'DOUBLE'
  AND description = 'Double in the PREX 2 arcade menu.';

CREATE TEMP TABLE _perfect_version AS
WITH releases(key, mixTitle) AS (
    VALUES
        ('1st',        'The 1st Dance Floor'),
        ('2nd',        '2nd Ultimate Remix'),
        ('OBG',        '3rd O.B.G'),
        ('Collection', 'The Collection'),
        ('Perfect',    'The Perfect Collection'),
        ('Extra',      'Extra')
)
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _perfect_chain AS
WITH RECURSIVE ancestors(target, versionId, parentVersionId, depth) AS (
    SELECT p.key, v.versionId, v.parentVersionId, 0
    FROM _perfect_version p JOIN version v USING (versionId) WHERE p.key IN ('Perfect', 'Extra')
    UNION ALL
    SELECT a.target, v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT target, versionId, depth FROM ancestors;

-- Snapshot ordinary charts and labels before changing their early history.
CREATE TEMP TABLE _perfect_active AS
WITH charts AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _perfect_chain p USING (versionId) JOIN operation o USING (operationId)
    WHERE p.target = 'Perfect'
), songs AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _perfect_chain p USING (versionId) JOIN operation o USING (operationId)
    WHERE p.target = 'Perfect'
), ratings AS (
    SELECT rv.chartId, rv.chartRatingId,
           row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _perfect_chain p USING (versionId) WHERE p.target = 'Perfect'
)
SELECT c.chartId, s.songId, m.internalTitle AS modeTitle
FROM charts e JOIN chart c USING (chartId) JOIN songs s USING (songId)
JOIN song USING (songId) JOIN cut k USING (cutId)
LEFT JOIN ratings q ON q.chartId = c.chartId AND q.distance = 1
LEFT JOIN chartRating r USING (chartRatingId, chartId)
LEFT JOIN mode m USING (modeId)
WHERE e.distance = 1 AND e.operationTitle <> 'DELETE' AND s.distance = 1
  AND s.operationTitle <> 'DELETE' AND k.internalTitle = 'Arcade';

CREATE TEMP TABLE _perfect_old_tags AS
WITH events AS (
    SELECT p.target, cl.chartId, l.internalTitle AS labelTitle, e.versionId, o.internalTitle AS operationTitle,
           e.internalDescription, row_number() OVER (PARTITION BY p.target, cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _perfect_active a JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion e USING (chartLabelId) JOIN _perfect_chain p ON p.versionId = e.versionId
    JOIN operation o USING (operationId)
)
SELECT * FROM events WHERE distance = 1;

CREATE TEMP TABLE _perfect_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, koreanTitle TEXT NOT NULL,
    bpmMin REAL NOT NULL, bpmMax REAL NOT NULL, debut TEXT NOT NULL, artists TEXT NOT NULL
);
INSERT INTO _perfect_track VALUES
    ('116', '1st Diva Remix',        '1st 디바 리믹스',        134,   134,   '1st', '["Fin.K.L","Cleo","Park Mee Kyung"]'),
    ('117', '1st Disco Remix',       '1st 디스코 리믹스',      137,   137,   '1st', '["Uhm Jung Hwa","Jo Sung Mo","Park Mee Kyung"]'),
    ('118', '1st Techno Remix',      '1st 테크노 리믹스',      150,   150,   '1st', '["Kim Gun Mo","Clon","Sechskies"]'),
    ('219', 'Jo Sung Mo Remix',      '조성모 리믹스',           150.8, 150.8, '2nd', '["Jo Sung Mo","BanYa"]'),
    ('220', 'Uhm Jung Hwa Remix',    '엄정화 리믹스',           137,   137,   '2nd', '["Uhm Jung Hwa"]'),
    ('223', 'SM Town Remix',         'SM 타운 리믹스',           98,    98,   '2nd', '["H.O.T.","S.E.S."]'),
    ('322', '3rd O.B.G. Diva Remix', '3rd O.B.G. 디바 리믹스', 138,   138,   'OBG', '["Fin.K.L","S#arp","Hans Band"]'),
    ('323', 'Park Mee Kyung Remix',  '박미경 리믹스',           136.2, 136.2, 'OBG', '["Park Mee Kyung"]');

CREATE TEMP TABLE _perfect_song_ids AS
SELECT t.*, k.cutId, c.categoryId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _perfect_track t JOIN cut k ON k.internalTitle = 'Remix'
JOIN category c ON c.internalTitle = 'K-POP';

CREATE TEMP VIEW _perfect_artists AS
SELECT t.songId, j.value AS title, j.key AS sortOrder, CASE j.key WHEN 0 THEN '' ELSE '&' END AS prefix
FROM _perfect_song_ids t CROSS JOIN json_each(t.artists) j;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.title), t.title
FROM (SELECT DISTINCT title FROM _perfect_artists) t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.title));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _perfect_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, t.sortOrder, t.prefix
FROM _perfect_artists t JOIN artist a ON lower(a.internalTitle) = lower(t.title);

-- Add the early BanYa Hard Mix history to the Infinity owner, not a new song.
CREATE TEMP VIEW _perfect_remixes AS
SELECT songId, code, debut FROM _perfect_song_ids
UNION ALL
SELECT s.songId, '327', 'OBG' FROM song s JOIN cut k USING (cutId)
WHERE s.internalTitle = 'BanYa Hard Mix' AND k.internalTitle = 'Remix';

CREATE TEMP VIEW _perfect_song_events AS
-- Follow the late Mix Appearances table for the early breaks; H1 disagrees about OBG.
SELECT songId, debut AS versionKey, 'INSERT' AS operationTitle FROM _perfect_remixes
UNION ALL
SELECT songId, CASE debut WHEN '1st' THEN '2nd' ELSE 'OBG' END, 'DELETE'
FROM _perfect_remixes WHERE debut IN ('1st', '2nd')
UNION ALL
SELECT songId, 'Collection', 'REVIVE' FROM _perfect_remixes WHERE debut IN ('1st', '2nd')
UNION ALL
SELECT songId, 'Extra', 'DELETE' FROM _perfect_remixes;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT e.songId, v.versionId, o.operationId, NULL
FROM _perfect_song_events e JOIN _perfect_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier) + row_number() OVER (ORDER BY code), songId, code
FROM _perfect_remixes;

-- Code and card events follow the active windows of the newly documented remixes.
INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM _perfect_song_events e JOIN _perfect_remixes t USING (songId)
JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
JOIN _perfect_version v ON v.key = e.versionKey JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _perfect_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, v.versionId
FROM _perfect_remixes t JOIN songCategory c USING (songId) JOIN _perfect_version v ON v.key = t.debut
JOIN category k USING (categoryId)
WHERE t.code <> '327' OR k.internalTitle = 'ORIGINAL';

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpmMin, bpmMax
FROM _perfect_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, v.versionId
FROM _perfect_remixes t JOIN songBpm b USING (songId) JOIN _perfect_version v ON v.key = t.debut
WHERE t.code <> '327' OR (b.bpmMin = 146 AND b.bpmMax = 195)
UNION ALL
SELECT b.songBpmId, g.songId, v.versionId
FROM songGameIdentifier g JOIN songBpm b USING (songId) JOIN _perfect_version v ON v.key = 'Perfect'
WHERE (g.gameIdentifier = '304' AND b.bpmMin = 124 AND b.bpmMax = 124)
   OR (g.gameIdentifier = '305' AND b.bpmMin = 160 AND b.bpmMax = 160);

CREATE TEMP VIEW _perfect_titles AS
WITH titles(code, languageTitle, title, versionKey) AS (
    VALUES
        ('111', 'Korean',  '증오',                  'Perfect'),
        ('225', 'English', '2nd Hidden Remix',     'Perfect'),
        ('225', 'Korean',  '클론&젝스키스 리믹스',  'Perfect'),
        ('304', 'English', 'With My Lover',        'Perfect'),
        ('304', 'Korean',  '님과 함께',             'Perfect'),
        ('305', 'English', 'An Interesting View', 'Perfect'),
        ('305', 'Korean',  '서울구경',              'Perfect'),
        ('318', 'Korean',  '우리는',                'Perfect'),
        ('327', 'English', 'BanYa Hard Mix',       'OBG'),
        ('327', 'Korean',  '반야 하드 믹스',        'OBG'),
        ('413', 'Korean',  '뛰어봐',                'Perfect'),
        ('414', 'Korean',  '런 투 유',              'Perfect')
)
SELECT g.songId, t.languageTitle, t.title, v.versionId
FROM titles t JOIN songGameIdentifier g ON g.gameIdentifier = t.code
JOIN _perfect_version v ON v.key = t.versionKey
UNION ALL
SELECT t.songId, 'English', t.title, v.versionId
FROM _perfect_song_ids t JOIN _perfect_version v ON v.key = t.debut
UNION ALL
SELECT t.songId, 'Korean', t.koreanTitle, v.versionId
FROM _perfect_song_ids t JOIN _perfect_version v ON v.key = t.debut;

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.songId, l.languageId),
       t.songId, l.languageId, t.title
FROM _perfect_titles t JOIN language l ON l.internalTitle = t.languageTitle
WHERE NOT EXISTS (SELECT 1 FROM songTitle s WHERE s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT s.songTitleId, t.songId, s.languageId, t.versionId
FROM _perfect_titles t JOIN language l ON l.internalTitle = t.languageTitle
JOIN songTitle s ON s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title;

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code),
       songId, '/img/card/PERFECT_' || code || '.png', 0
FROM _perfect_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM _perfect_song_events e JOIN _perfect_remixes t USING (songId) JOIN songCard c USING (songId)
JOIN _perfect_version v ON v.key = e.versionKey JOIN operation o ON o.internalTitle = e.operationTitle
WHERE t.code <> '327' OR c.path = '/img/card/misc/banya-hard-remix-18.png';

-- Reuse the existing card records rather than creating more PNGs.
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _perfect_version v ON v.key = 'Perfect' JOIN operation o ON o.internalTitle = 'INSERT'
WHERE g.gameIdentifier IN ('304', '305') AND c.path = '/img/card/' || g.gameIdentifier || '-revive.png';

CREATE TEMP TABLE _perfect_chart_ids AS
WITH levels(code, slot, level, versionKey) AS (
    VALUES
        -- The two Double slots are visible; which pattern continues after PC is unverified.
        ('112', 'ALT_D', '04', 'Perfect'),
        ('112', 'OBG_H', '04', 'Perfect'),
        ('116', 'RS',    '04', '1st'),
        ('117', 'RS',    '04', '1st'),
        ('118', 'RS',    '06', '1st'),
        ('214', 'N',     '03', 'Perfect'),
        ('219', 'RS',    '04', '2nd'),
        ('219', 'RD',    '04', '2nd'),
        ('220', 'RS',    '04', '2nd'),
        ('220', 'RD',    '04', '2nd'),
        ('223', 'RS',    '06', '2nd'),
        ('223', 'RD',    '06', '2nd'),
        ('322', 'RS',    '04', 'OBG'),
        ('322', 'RD',    '04', 'OBG'),
        ('323', 'RS',    '04', 'OBG'),
        ('323', 'RD',    '04', 'OBG'),
        ('327', 'RS',    '06', 'OBG'),
        ('327', 'RD',    '06', 'OBG'),
        ('327', 'RC',    '06', 'Perfect')
)
SELECT l.*, g.songId, v.versionId AS debutVersionId,
       CASE WHEN l.slot IN ('RD', 'ALT_D') THEN 'Double' ELSE 'Single' END AS modeTitle,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY l.code, l.slot) AS chartId
FROM levels l JOIN songGameIdentifier g ON g.gameIdentifier = l.code
JOIN _perfect_version v ON v.key = l.versionKey;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _perfect_chart_ids;

-- No named step credit is verified for the new chart records.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _perfect_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, c.debutVersionId, o.operationId, NULL
FROM _perfect_chart_ids c JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _perfect_chart_ids c JOIN _perfect_song_events e USING (songId)
JOIN _perfect_version v ON v.key = e.versionKey JOIN operation o ON o.internalTitle = e.operationTitle
WHERE v.versionId <> c.debutVersionId AND e.operationTitle <> 'INSERT'
  AND (c.slot <> 'RC' OR e.versionKey = 'Extra')
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _perfect_chart_ids c JOIN _perfect_version v ON v.key = 'Extra'
JOIN operation o ON o.internalTitle = 'DELETE' WHERE c.slot IN ('N', 'OBG_H', 'ALT_D');

-- IDs identify specific early patterns, not just other charts with equal levels.
CREATE TEMP TABLE _perfect_chart_fixes AS
WITH fixes(code, chartId, modeTitle, level, perfectOp, extraOp) AS (
    VALUES
        ('205', 91,   'Single', '04', 'REVIVE', 'DELETE'),
        ('205', 95,   'Double', '05', NULL,     NULL),
        ('212', 137,  'Single', '06', NULL,     NULL),
        ('312', 3129, 'Single', NULL, 'DELETE', 'REVIVE'),
        ('516', 111,  'Single', '09', 'INSERT', NULL)
)
SELECT f.* FROM fixes f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId, NULL
FROM _perfect_chart_fixes f JOIN _perfect_version v ON v.key IN ('Perfect', 'Extra')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Perfect' THEN f.perfectOp ELSE f.extraOp END;

CREATE TEMP VIEW _perfect_ratings AS
SELECT chartId, modeTitle, level, debutVersionId AS versionId FROM _perfect_chart_ids
UNION ALL
SELECT f.chartId, f.modeTitle, f.level, v.versionId
FROM _perfect_chart_fixes f JOIN _perfect_version v ON v.key = 'Perfect' WHERE f.level IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId, d.difficultyId),
       c.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, level FROM _perfect_ratings) c
JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = c.level
WHERE NOT EXISTS (SELECT 1 FROM chartRating r WHERE r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, c.versionId
FROM _perfect_ratings c JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = c.level
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

CREATE TEMP VIEW _perfect_tag_fix AS
WITH regularDouble AS (
    SELECT chartId FROM _perfect_active WHERE modeTitle = 'Double'
)
SELECT chartId, 'NORMAL' AS labelTitle, 'INSERT' AS operationTitle
FROM _perfect_old_tags WHERE target = 'Perfect' AND labelTitle = 'EASY' AND operationTitle <> 'DELETE'
UNION ALL
SELECT chartId, 'EASY', 'DELETE'
FROM _perfect_old_tags WHERE target = 'Perfect' AND labelTitle = 'EASY' AND operationTitle <> 'DELETE'
UNION ALL
SELECT c.chartId, 'DOUBLE', 'INSERT' FROM regularDouble c
WHERE NOT EXISTS (
    SELECT 1 FROM _perfect_old_tags t
    WHERE t.target = 'Perfect' AND t.chartId = c.chartId AND t.labelTitle = 'DOUBLE' AND t.operationTitle <> 'DELETE'
)
UNION ALL
SELECT c.chartId, 'FREESTYLE', 'DELETE'
FROM regularDouble c JOIN _perfect_old_tags t USING (chartId)
WHERE t.target = 'Perfect' AND t.labelTitle = 'FREESTYLE' AND t.operationTitle <> 'DELETE';

CREATE TEMP VIEW _perfect_tags AS
SELECT f.chartId, f.labelTitle, v.versionId, f.operationTitle, NULL AS internalDescription
FROM _perfect_tag_fix f JOIN _perfect_version v ON v.key = 'Perfect'
UNION ALL
SELECT f.chartId, f.labelTitle, v.versionId,
       CASE WHEN p.operationTitle IS NULL OR p.operationTitle = 'DELETE' THEN 'DELETE' ELSE 'INSERT' END,
       p.internalDescription
FROM _perfect_tag_fix f JOIN _perfect_version v ON v.key = 'Extra'
LEFT JOIN _perfect_old_tags p ON p.target = 'Extra' AND p.chartId = f.chartId AND p.labelTitle = f.labelTitle
WHERE p.versionId IS NOT v.versionId
UNION ALL
SELECT c.chartId, CASE c.slot WHEN 'N' THEN 'NORMAL' WHEN 'OBG_H' THEN 'HARD'
                            WHEN 'ALT_D' THEN 'DOUBLE' ELSE 'CRAZY' END,
       v.versionId, CASE v.key WHEN 'Perfect' THEN 'INSERT' ELSE 'DELETE' END, NULL
FROM _perfect_chart_ids c JOIN _perfect_version v ON v.key IN ('Perfect', 'Extra')
WHERE c.slot IN ('N', 'OBG_H', 'ALT_D', 'RC')
UNION ALL
SELECT f.chartId, 'CRAZY', v.versionId, CASE v.key WHEN 'Perfect' THEN 'INSERT' ELSE 'DELETE' END, NULL
FROM _perfect_chart_fixes f JOIN _perfect_version v ON v.key IN ('Perfect', 'Extra')
WHERE f.code = '516';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, l.labelId),
       t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _perfect_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, t.internalDescription
FROM _perfect_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN operation o ON o.internalTitle = t.operationTitle
ON CONFLICT (chartLabelId, versionId) DO UPDATE
SET operationId = excluded.operationId, internalDescription = excluded.internalDescription;

DROP VIEW _perfect_tags;
DROP VIEW _perfect_tag_fix;
DROP VIEW _perfect_ratings;
DROP TABLE _perfect_chart_fixes;
DROP TABLE _perfect_chart_ids;
DROP VIEW _perfect_titles;
DROP VIEW _perfect_song_events;
DROP VIEW _perfect_remixes;
DROP VIEW _perfect_artists;
DROP TABLE _perfect_song_ids;
DROP TABLE _perfect_track;
DROP TABLE _perfect_old_tags;
DROP TABLE _perfect_active;
DROP TABLE _perfect_chain;
DROP TABLE _perfect_version;

COMMIT;
