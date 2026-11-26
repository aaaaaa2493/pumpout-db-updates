-- Iteration 13: complete the Korean arcade Extra catalog after 00–12.
-- Release table: https://yuuto.kr/w/펌프_잇_업_EXTRA/수록곡
-- Chart archive: https://web.archive.org/web/20060703044012id_/http://stageclear.net/data_extra.htm
-- Mix appearances: https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- F2 file numbers and Non Stop Remix: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- Arcade menus and Bonus Stage charts: https://youtu.be/oBVuYnBvXPU, https://youtu.be/BsAicst-pw8, https://youtu.be/sj9E5-6XJV4
-- Cabinet ratings: https://youtu.be/AG69mhfHK64?t=4860, https://youtu.be/AG69mhfHK64?t=6130
-- Final Audition Episode 1 ordinary Double lineage: https://youtu.be/i6znlPD9VI8?t=18
-- Sechskies Remix: SE and Collection release tables (Yuuto), early levels (LNAXO/H1).
-- Perfect Collection Double and Remix Crazy: https://youtu.be/JIASZUg6Sao?t=14, https://youtu.be/g1b-8GJjtCY?t=20
-- Extra S6/D6 menu: https://youtu.be/NgDdcsf-HoI?t=5, https://youtu.be/w6OgNXuV1P8?t=0
-- Apply once after 12: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _extra_version AS
WITH releases(key, mixTitle) AS (
    VALUES
        ('OBG',      '3rd O.B.G'),
        ('SE',       'The O.B.G / Season Evolution'),
        ('Collection', 'The Collection'),
        ('Perfect',  'The Perfect Collection'),
        ('Extra',    'Extra'),
        ('Premiere', 'The Premiere'),
        ('PREX',     'The Prex')
)
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

-- Capture Extra and the first inheriting release before making changes.
CREATE TEMP TABLE _extra_chain AS
WITH RECURSIVE ancestors(target, versionId, parentVersionId, depth) AS (
    SELECT p.key, v.versionId, v.parentVersionId, 0
    FROM _extra_version p JOIN version v USING (versionId) WHERE p.key IN ('Extra', 'Premiere')
    UNION ALL
    SELECT a.target, v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT target, versionId, depth FROM ancestors;

CREATE TEMP TABLE _extra_chart_state AS
WITH events AS (
    SELECT p.target, c.chartId, c.versionId, o.internalTitle AS operationTitle, c.internalDescription,
           row_number() OVER (PARTITION BY p.target, c.chartId ORDER BY p.depth) AS distance
    FROM chartVersion c JOIN _extra_chain p USING (versionId) JOIN operation o USING (operationId)
), ratings AS (
    SELECT p.target, r.chartId, r.chartRatingId,
           row_number() OVER (PARTITION BY p.target, r.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion r JOIN _extra_chain p USING (versionId)
)
SELECT e.target, e.chartId, c.songId, e.versionId, e.operationTitle, e.internalDescription,
       q.chartRatingId, m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
FROM events e JOIN chart c USING (chartId)
LEFT JOIN ratings q ON q.target = e.target AND q.chartId = e.chartId AND q.distance = 1
LEFT JOIN chartRating r USING (chartRatingId, chartId)
LEFT JOIN mode m USING (modeId) LEFT JOIN difficulty d USING (difficultyId)
WHERE e.distance = 1;

CREATE TEMP TABLE _extra_active AS
WITH songs AS (
    SELECT s.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY s.songId ORDER BY p.depth) AS distance
    FROM songVersion s JOIN _extra_chain p USING (versionId) JOIN operation o USING (operationId)
    WHERE p.target = 'Extra'
)
SELECT c.*,
       (SELECT g.gameIdentifier FROM songGameIdentifier g
        WHERE g.songId = c.songId ORDER BY g.songGameIdentifierId LIMIT 1) AS code,
       k.internalTitle AS cutTitle
FROM _extra_chart_state c JOIN songs s USING (songId) JOIN song USING (songId) JOIN cut k USING (cutId)
WHERE c.target = 'Extra' AND c.operationTitle <> 'DELETE'
  AND s.distance = 1 AND s.operationTitle <> 'DELETE';

CREATE TEMP TABLE _extra_label_state AS
WITH events AS (
    SELECT p.target, cl.chartId, cl.chartLabelId, l.internalTitle AS labelTitle, o.internalTitle AS operationTitle,
           e.versionId, e.internalDescription,
           row_number() OVER (PARTITION BY p.target, cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _extra_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion e USING (chartLabelId) JOIN _extra_chain p ON p.versionId = e.versionId
    JOIN operation o USING (operationId)
)
SELECT * FROM events WHERE distance = 1;

CREATE TEMP TABLE _extra_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, cutTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpmMin REAL NOT NULL, bpmMax REAL NOT NULL,
    debut TEXT NOT NULL, artists TEXT NOT NULL, card TEXT NOT NULL
);
INSERT INTO _extra_track VALUES
    ('325', 'Park Jin Young Remix',    'Remix',  'K-POP',    116.5, 116.5, 'OBG',   '["Park Jin Young"]',           'EXTRA_325.png'),
    ('415', 'Sechskies Remix',         'Remix',  'K-POP',    106,   150,   'SE',    '["Sechskies"]',                '415.png'),
    ('923', 'First Love (Techno Mix)', 'Arcade', 'K-POP',    142.8, 142.8, 'Extra', '["Clon"]',                     '923.png'),
    ('924', 'Extra Hip-Hop Remix',     'Remix',  'K-POP',     98,   120.9, 'Extra', '["Honey Family","People Crew"]', '924.png'),
    ('925', 'E-Paksa Remix',           'Remix',  'K-POP',    151.8, 151.8, 'Extra', '["E-Paksa"]',                  '925.png'),
    ('926', 'Extra Disco Remix',       'Remix',  'K-POP',    109.9, 109.9, 'Extra', '["O-24","X-Teen"]',            '926.png'),
    ('927', 'Extra Deux Remix',        'Remix',  'K-POP',    100,   115,   'Extra', '["Lee Hyun Do","Deux"]',       '927.png');

CREATE TEMP TABLE _extra_title(code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL,
                              PRIMARY KEY (code, languageTitle));
INSERT INTO _extra_title SELECT code, 'English', title FROM _extra_track;
INSERT INTO _extra_title VALUES
    ('318', 'Korean',  '우리는'),
    ('325', 'Korean',  '박진영 리믹스'),
    ('414', 'Korean',  '런 투 유'),
    ('415', 'Korean',  '젝스키스 리믹스'),
    ('906', 'Korean',  '스타리안'),
    ('909', 'Korean',  '자책'),
    ('913', 'English', 'Lazenski Can Can'),
    ('913', 'Korean',  '라젠스키 캉캉'),
    ('923', 'Korean',  '초련 (Techno Mix)'),
    ('924', 'Korean',  '엑스트라 힙합 리믹스'),
    ('925', 'Korean',  '이박사 리믹스'),
    ('926', 'Korean',  '엑스트라 디스코 리믹스'),
    ('927', 'Korean',  '엑스트라 듀스 리믹스');

CREATE TEMP TABLE _extra_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _extra_track t JOIN cut c ON c.internalTitle = t.cutTitle
JOIN category cat ON cat.internalTitle = t.categoryTitle JOIN _extra_version v ON v.key = t.debut;

CREATE TEMP VIEW _extra_artists AS
SELECT t.songId, j.value AS title, j.key AS sortOrder, CASE j.key WHEN 0 THEN '' ELSE '&' END AS prefix
FROM _extra_song_ids t CROSS JOIN json_each(t.artists) j;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.title), t.title
FROM (SELECT DISTINCT title FROM _extra_artists) t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.title));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _extra_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, t.sortOrder, t.prefix
FROM _extra_artists t JOIN artist a ON lower(a.internalTitle) = lower(t.title);

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, t.debutVersionId, o.operationId, NULL
FROM _extra_song_ids t JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT t.songId, v.versionId, o.operationId, NULL
FROM _extra_song_ids t JOIN _extra_version v ON v.key = 'Premiere' JOIN operation o ON o.internalTitle = 'DELETE';

-- Stage access goes on the song; the Expert charts keep their mode-only description.
-- The Premiere already deletes both songs, and their PREX revivals have no unlock note.
UPDATE songVersion
SET internalDescription = CASE
    WHEN songId = (SELECT songId FROM songGameIdentifier WHERE gameIdentifier = '904')
    THEN 'Available in Stage 2 after clearing a Stage 1 eXtra eXpert chart.'
    ELSE 'Available in Stage 3 after clearing a Stage 2 eXtra eXpert chart.'
END
WHERE versionId = (SELECT versionId FROM _extra_version WHERE key = 'Extra')
  AND songId IN (SELECT songId FROM songGameIdentifier WHERE gameIdentifier IN ('904', '912'));

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier) + row_number() OVER (ORDER BY code), songId, code
FROM _extra_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _extra_song_ids t JOIN songGameIdentifier g USING (songId) JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM _extra_song_ids t JOIN songGameIdentifier g USING (songId)
JOIN _extra_version v ON v.key = 'Premiere' JOIN operation o ON o.internalTitle = 'DELETE';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _extra_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, c.songId, t.debutVersionId
FROM _extra_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpmMin, bpmMax
FROM _extra_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, t.debutVersionId
FROM _extra_song_ids t JOIN songBpm b USING (songId)
UNION ALL
SELECT b.songBpmId, b.songId, v.versionId
FROM songGameIdentifier g JOIN songBpm b USING (songId)
JOIN _extra_version v ON v.key = 'Extra'
WHERE g.gameIdentifier = '913' AND b.bpmMin = 196.3 AND b.bpmMax = 197.5;

CREATE TEMP VIEW _extra_titles AS
SELECT g.songId, t.languageTitle, t.title, coalesce(s.debutVersionId, v.versionId) AS versionId
FROM _extra_title t JOIN songGameIdentifier g ON g.gameIdentifier = t.code
LEFT JOIN _extra_song_ids s USING (code) JOIN _extra_version v ON v.key = 'Extra';

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.songId, l.languageId),
       t.songId, l.languageId, t.title
FROM _extra_titles t JOIN language l ON l.internalTitle = t.languageTitle
WHERE NOT EXISTS (SELECT 1 FROM songTitle s WHERE s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT s.songTitleId, t.songId, s.languageId, t.versionId
FROM _extra_titles t JOIN language l ON l.internalTitle = t.languageTitle
JOIN songTitle s ON s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title;

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code),
       songId, '/img/card/' || card, 0
FROM _extra_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _extra_song_ids t JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM _extra_song_ids t JOIN songCard c USING (songId)
JOIN _extra_version v ON v.key = 'Premiere' JOIN operation o ON o.internalTitle = 'DELETE'
UNION ALL
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _extra_version v ON v.key IN ('Extra', 'Premiere')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Extra' THEN 'INSERT' ELSE 'DELETE' END
WHERE g.gameIdentifier = '913' AND c.path = '/img/card/913.png';

-- Ordinary slots absent from Extra, but still available in The Premiere.
CREATE TEMP TABLE _extra_removed AS
WITH removed(code, labelTitle, modeTitle, level) AS (
    VALUES
        ('203', 'HARD',  'Single', '05'),
        ('205', 'HARD',  'Single', '08'),
        ('205', NULL,    'Double', '07'),
        ('302', 'CRAZY', 'Single', '06'),
        ('402', 'CRAZY', 'Single', '08'),
        ('403', 'CRAZY', 'Single', '06'),
        ('404', 'CRAZY', 'Single', '06'),
        ('414', 'CRAZY', 'Single', '04'),
        ('501', 'CRAZY', 'Single', '06')
)
SELECT a.chartId
FROM removed r JOIN _extra_active a ON a.code = r.code AND a.modeTitle = r.modeTitle AND a.difficultyTitle = r.level
WHERE r.labelTitle IS NULL OR EXISTS (
    SELECT 1 FROM _extra_label_state l
    WHERE l.target = 'Extra' AND l.chartId = a.chartId AND l.labelTitle = r.labelTitle AND l.operationTitle <> 'DELETE'
);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT a.chartId, v.versionId, o.operationId,
       CASE WHEN v.key = 'Premiere' THEN p.internalDescription END
FROM _extra_removed a JOIN _extra_chart_state p ON p.chartId = a.chartId AND p.target = 'Premiere'
CROSS JOIN _extra_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Extra' THEN 'DELETE' ELSE 'REVIVE' END
WHERE v.key IN ('Extra', 'Premiere');

CREATE TEMP TABLE _extra_expert AS
WITH levels(code, modeTitle, oldLevel, tier) AS (
    VALUES
        ('205', 'Single', '05', '03'),
        ('303', 'Single', '07', '02'),
        ('405', 'Single', '10', '03'),
        ('505', 'Single', '08', '01'),
        ('516', 'Single', '04', '04'),
        ('911', 'Single', '03', '03'),
        ('911', 'Double', '03', '03'),
        ('913', 'Single', '06', '06'),
        ('913', 'Double', '06', '06'),
        ('915', 'Single', '05', '01'),
        ('922', 'Single', '04', '04')
)
SELECT a.chartId, l.modeTitle, l.tier, a.difficultyTitle, a.versionId
FROM levels l JOIN _extra_active a ON a.code = l.code AND a.modeTitle = l.modeTitle AND a.difficultyTitle = l.oldLevel
WHERE a.internalDescription IS NOT NULL OR EXISTS (
    SELECT 1 FROM _extra_label_state t
    WHERE t.target = 'Extra' AND t.chartId = a.chartId AND t.labelTitle = 'CRAZY' AND t.operationTitle <> 'DELETE'
);

-- The PREX 2 chart shares a diagnostic passage with the archived Extra Single.
CREATE TEMP TABLE _extra_monkey AS
SELECT cv.chartId
FROM songGameIdentifier g JOIN chart c USING (songId) JOIN chartVersion cv USING (chartId)
JOIN _extra_version v ON v.key = 'PREX' AND v.versionId = cv.versionId
JOIN operation o ON o.operationId = cv.operationId AND o.internalTitle = 'INSERT'
JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
WHERE g.gameIdentifier = '916' AND l.internalTitle = 'CRAZY';

UPDATE chartVersion
SET internalDescription = 'Available in eXtra eXpert mode.'
WHERE versionId = (SELECT versionId FROM _extra_version WHERE key = 'Extra')
  AND chartId IN (SELECT chartId FROM _extra_expert);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, v.versionId, o.operationId, 'Available in eXtra eXpert mode.'
FROM _extra_expert x JOIN _extra_version v ON v.key = 'Extra' AND x.versionId <> v.versionId
JOIN operation o ON o.internalTitle = 'EXISTS'
UNION ALL
SELECT x.chartId, v.versionId, o.operationId, p.internalDescription
FROM _extra_expert x JOIN _extra_chart_state p ON p.chartId = x.chartId AND p.target = 'Premiere'
JOIN _extra_version v ON v.key = 'Premiere' AND p.versionId <> v.versionId
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE p.operationTitle <> 'DELETE'
UNION ALL
SELECT x.chartId, v.versionId, o.operationId,
       CASE WHEN v.key = 'Extra' THEN 'Available in eXtra eXpert mode.' END
FROM _extra_monkey x JOIN _extra_version v ON v.key IN ('Extra', 'Premiere')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Extra' THEN 'INSERT' ELSE 'DELETE' END;

UPDATE chartVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
WHERE versionId = (SELECT versionId FROM _extra_version WHERE key = 'PREX')
  AND chartId IN (SELECT chartId FROM _extra_monkey);

-- Two different D layouts are documented for 922. The surviving line is
-- the ordinary Double; the archived Expert layout belongs to Extra only.
CREATE TEMP TABLE _extra_episode_one AS
SELECT chartId FROM _extra_active
WHERE code = '922' AND modeTitle = 'Double' AND internalDescription = 'Xtra Xpert Double.';

UPDATE chartVersion SET internalDescription = NULL
WHERE versionId = (SELECT versionId FROM _extra_version WHERE key = 'Extra')
  AND chartId IN (SELECT chartId FROM _extra_episode_one);

CREATE TEMP TABLE _extra_chart_ids AS
WITH levels(code, slot, difficultyTitle, debut) AS (
    VALUES
        ('205', 'XD', '03', 'Extra'),
        ('303', 'XD', '02', 'Extra'),
        ('325', 'RS', '06', 'OBG'),
        ('325', 'RD', '06', 'OBG'),
        ('405', 'XD', '03', 'Extra'),
        -- Early continuity with Extra is unverified. Yuuto gives SE 6 and Collection/Perfect 5;
        -- for PC's separate Crazy use LNAXO's 6. Those early numbers are working values.
        ('415', 'EarlyRS', '06', 'SE'),
        ('415', 'EarlyRD', '06', 'SE'),
        ('415', 'EarlyRC', '06', 'Perfect'),
        ('415', 'RS', '06', 'Extra'),
        ('415', 'RD', '06', 'Extra'),
        ('505', 'XD', '01', 'Extra'),
        ('516', 'XD', '04', 'Extra'),
        ('915', 'XD', '01', 'Extra'),
        ('916', 'XD', '01', 'Extra'),
        ('922', 'XD', '04', 'Extra'),
        ('923', 'XS', '02', 'Extra'),
        ('923', 'XD', '02', 'Extra'),
        ('924', 'RS', '03', 'Extra'),
        ('924', 'RD', '03', 'Extra'),
        ('925', 'RS', '04', 'Extra'),
        ('925', 'RD', '04', 'Extra'),
        ('926', 'RS', '05', 'Extra'),
        ('926', 'RD', '05', 'Extra'),
        ('927', 'RS', '06', 'Extra'),
        ('927', 'RD', '06', 'Extra')
)
SELECT l.*, g.songId, v.versionId AS debutVersionId,
       CASE WHEN l.slot IN ('XD', 'RD', 'EarlyRD') THEN 'Double' ELSE 'Single' END AS modeTitle,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY l.slot LIKE 'Early%', l.code, l.slot) AS chartId
FROM levels l JOIN songGameIdentifier g ON g.gameIdentifier = l.code
JOIN _extra_version v ON v.key = l.debut;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _extra_chart_ids;

-- ANDAMIRO is a fallback where the chart-specific author is unconfirmed.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _extra_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, c.debutVersionId, o.operationId,
       CASE WHEN c.slot IN ('XS', 'XD') THEN 'Available in eXtra eXpert mode.' END
FROM _extra_chart_ids c JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _extra_chart_ids c
JOIN _extra_version v ON v.key = CASE WHEN c.slot LIKE 'Early%' THEN 'Extra' ELSE 'Premiere' END
JOIN operation o ON o.internalTitle = 'DELETE';

-- Remix Crazy is a separate Single chart in Perfect Collection, not in Extra.
INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + 1, c.chartId, l.labelId
FROM _extra_chart_ids c JOIN label l ON l.internalTitle = 'CRAZY'
WHERE c.slot = 'EarlyRC';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _extra_chart_ids c JOIN chartLabel cl USING (chartId)
JOIN _extra_version v ON v.key IN ('Perfect', 'Extra')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Perfect' THEN 'INSERT' ELSE 'DELETE' END
WHERE c.slot = 'EarlyRC';

CREATE TEMP VIEW _extra_rating_fix AS
WITH ordinary(code, labelTitle, modeTitle, oldLevel, newLevel) AS (
    VALUES
        ('112', 'DOUBLE', 'Double', '07', '05'),
        ('402', 'NORMAL', 'Single', '04', '02'),
        ('402', 'HARD',   'Single', '03', '04'),
        ('405', 'NORMAL', 'Single', '04', '07'),
        ('414', 'NORMAL', 'Single', '04', '03'),
        ('505', 'HARD',   'Single', '06', '05'),
        ('506', 'DOUBLE', 'Double', '03', '04')
)
SELECT chartId, modeTitle, tier AS difficultyTitle
FROM _extra_expert WHERE difficultyTitle <> tier
UNION ALL
SELECT a.chartId, f.modeTitle, f.newLevel
FROM ordinary f JOIN _extra_active a ON a.code = f.code AND a.modeTitle = f.modeTitle AND a.difficultyTitle = f.oldLevel
WHERE f.labelTitle = 'DOUBLE' OR EXISTS (
    SELECT 1 FROM _extra_label_state l
    WHERE l.target = 'Extra' AND l.chartId = a.chartId AND l.labelTitle = f.labelTitle AND l.operationTitle <> 'DELETE'
)
UNION ALL
SELECT a.chartId, 'Single', '06'
FROM _extra_active a JOIN _extra_label_state l USING (chartId)
WHERE a.code = '212' AND a.chartRatingId IS NULL
  AND l.target = 'Extra' AND l.labelTitle = 'HARD' AND l.operationTitle <> 'DELETE'
UNION ALL
SELECT chartId, 'Double', '10' FROM _extra_episode_one;

CREATE TEMP VIEW _extra_ratings AS
SELECT chartId, modeTitle, difficultyTitle, debutVersionId AS versionId FROM _extra_chart_ids
UNION ALL
SELECT c.chartId, c.modeTitle, '05', v.versionId
FROM _extra_chart_ids c JOIN _extra_version v ON v.key = 'Collection'
WHERE c.slot IN ('EarlyRS', 'EarlyRD')
UNION ALL
SELECT f.chartId, f.modeTitle, f.difficultyTitle, v.versionId
FROM _extra_rating_fix f JOIN _extra_version v ON v.key = 'Extra'
UNION ALL
SELECT m.chartId, 'Single', '01', v.versionId
FROM _extra_monkey m JOIN _extra_version v ON v.key = 'Extra';

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId, d.difficultyId),
       c.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, difficultyTitle FROM _extra_ratings) c
JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = c.difficultyTitle
WHERE NOT EXISTS (SELECT 1 FROM chartRating r WHERE r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT p.chartRatingId, p.chartId, v.versionId
FROM _extra_rating_fix f JOIN _extra_chart_state p ON p.chartId = f.chartId AND p.target = 'Premiere'
JOIN _extra_version v ON v.key = 'Premiere'
WHERE p.chartRatingId IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM chartRatingVersion e WHERE e.chartId = p.chartId AND e.versionId = v.versionId
);

DELETE FROM chartRatingVersion
WHERE versionId = (SELECT versionId FROM _extra_version WHERE key = 'Extra')
  AND chartId IN (SELECT chartId FROM _extra_rating_fix);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, c.versionId
FROM _extra_ratings c JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = c.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

CREATE TEMP TABLE _extra_tag_fix AS
WITH ordinaryDouble AS (
    SELECT a.chartId FROM _extra_active a
    WHERE a.cutTitle = 'Arcade' AND a.modeTitle = 'Double'
      AND a.chartId NOT IN (SELECT chartId FROM _extra_removed)
      AND a.chartId NOT IN (SELECT chartId FROM _extra_expert)
      AND (a.internalDescription IS NULL OR a.chartId IN (SELECT chartId FROM _extra_episode_one))
)
SELECT chartId, 'NORMAL' AS labelTitle, 'INSERT' AS operationTitle
FROM _extra_label_state WHERE target = 'Extra' AND labelTitle = 'EASY' AND operationTitle <> 'DELETE'
UNION ALL
SELECT chartId, 'EASY', 'DELETE'
FROM _extra_label_state WHERE target = 'Extra' AND labelTitle = 'EASY' AND operationTitle <> 'DELETE'
UNION ALL
SELECT c.chartId, 'DOUBLE', 'INSERT'
FROM ordinaryDouble c
WHERE NOT EXISTS (
    SELECT 1 FROM _extra_label_state l
    WHERE l.target = 'Extra' AND l.chartId = c.chartId AND l.labelTitle = 'DOUBLE' AND l.operationTitle <> 'DELETE'
)
UNION ALL
SELECT c.chartId, 'FREESTYLE', 'DELETE'
FROM ordinaryDouble c JOIN _extra_label_state l USING (chartId)
WHERE l.target = 'Extra' AND l.labelTitle = 'FREESTYLE' AND l.operationTitle <> 'DELETE'
UNION ALL
SELECT c.chartId, l.labelTitle, 'DELETE'
FROM _extra_expert c JOIN _extra_label_state l USING (chartId)
WHERE l.target = 'Extra' AND l.labelTitle IN ('CRAZY', 'DOUBLE', 'FREESTYLE', 'NIGHTMARE')
  AND l.operationTitle <> 'DELETE';

CREATE TEMP VIEW _extra_tags AS
SELECT f.chartId, f.labelTitle, v.versionId, f.operationTitle, NULL AS internalDescription
FROM _extra_tag_fix f JOIN _extra_version v ON v.key = 'Extra'
UNION ALL
SELECT f.chartId, f.labelTitle, v.versionId,
       CASE WHEN p.operationTitle IS NULL OR p.operationTitle = 'DELETE' THEN 'DELETE' ELSE 'INSERT' END,
       p.internalDescription
FROM _extra_tag_fix f JOIN _extra_version v ON v.key = 'Premiere'
LEFT JOIN _extra_label_state p ON p.target = 'Premiere' AND p.chartId = f.chartId AND p.labelTitle = f.labelTitle
WHERE p.versionId IS NOT v.versionId;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, l.labelId),
       t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _extra_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

DELETE FROM chartLabelVersion
WHERE versionId = (SELECT versionId FROM _extra_version WHERE key = 'Extra')
  AND chartLabelId IN (
      SELECT cl.chartLabelId
      FROM _extra_tag_fix t JOIN label l ON l.internalTitle = t.labelTitle
      JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
  );

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, t.internalDescription
FROM _extra_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN operation o ON o.internalTitle = t.operationTitle;

DROP VIEW _extra_tags;
DROP TABLE _extra_tag_fix;
DROP VIEW _extra_ratings;
DROP VIEW _extra_rating_fix;
DROP TABLE _extra_chart_ids;
DROP TABLE _extra_episode_one;
DROP TABLE _extra_monkey;
DROP TABLE _extra_expert;
DROP TABLE _extra_removed;
DROP VIEW _extra_titles;
DROP VIEW _extra_artists;
DROP TABLE _extra_song_ids;
DROP TABLE _extra_title;
DROP TABLE _extra_track;
DROP TABLE _extra_label_state;
DROP TABLE _extra_active;
DROP TABLE _extra_chart_state;
DROP TABLE _extra_chain;
DROP TABLE _extra_version;

COMMIT;
