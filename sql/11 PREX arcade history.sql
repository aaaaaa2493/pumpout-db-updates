-- Iteration 11: restore the international arcade The PREX catalog after 00-10.
-- Release table: https://yuuto.kr/w/펌프_잇_업_THE_PREX/수록곡
-- Mix appearances: https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Chart references: https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- Arcade menus: https://youtu.be/z-x4G54k5MU, https://youtu.be/C5mlGeqvT_Q,
-- https://youtu.be/nJFtn6zFGVo and https://youtu.be/jyXdOOzctNk
-- 913 title and Double 5: https://youtu.be/JFVSGequLKo?t=2
-- 2nd release ratings: https://d.namu.moe/w/펌프%20잇%20업%20The%202nd%20Dance%20Floor
-- The Collection ratings: https://yuuto.kr/w/펌프_잇_업_The_Collection/수록곡
-- Monkey Magic: https://youtu.be/nJFtn6zFGVo?t=27, https://youtu.be/UhQMqvvRySk?t=73
-- Apply once after 10: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _prex_version AS
WITH releases(key, mixTitle) AS (
    VALUES
        ('2nd',        '2nd Ultimate Remix'),
        ('OBG',        '3rd O.B.G'),
        ('Collection', 'The Collection'),
        ('Extra',      'Extra'),
        ('Premiere',   'The Premiere'),
        ('PREX',       'The Prex'),
        ('Rebirth',    'The Rebirth'),
        ('PREX 2',     'The Prex 2')
)
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _prex_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM _prex_version p JOIN version v USING (versionId) WHERE p.key = 'PREX'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

CREATE TEMP TABLE _prex_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, artistTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpm REAL NOT NULL, debut TEXT NOT NULL, card TEXT NOT NULL
);
-- Pump Haven leaves the six Premiere covers uncredited; the original artists
-- are not necessarily the performers in the game. H1 and LNAXO give 131 for 604
-- (the PREX card prints 136).
INSERT INTO _prex_track VALUES
    ('210', 'Love',                  'S.E.S.',     'K-POP',        95,   '2nd',      'PREX_210.png'),
    ('211', 'Please',                'Kim Gun Mo', 'K-POP',       132.1, '2nd',      'PREX_211.png'),
    ('217', 'Tell Me, Tell Me',      'S#arp',      'K-POP',       130,   '2nd',      'PREX_217.png'),
    ('218', 'Heart Break',           'Jo Sung Mo', 'K-POP',       150.9, '2nd',      'PREX_218.png'),
    ('314', 'Lover''s Grief',        'g.o.d.',      'K-POP',       106,   'OBG',      '314.png'),
    ('601', 'Oops! I Did It Again',  'Uncredited', 'WORLD MUSIC',  95,   'Premiere', '601.png'),
    ('602', 'Bye Bye Bye',           'Uncredited', 'WORLD MUSIC',  87,   'Premiere', '602.png'),
    ('603', 'I Need to Know',        'Uncredited', 'WORLD MUSIC', 115,   'Premiere', '603.png'),
    ('604', 'Let''s Get Loud!',      'Uncredited', 'WORLD MUSIC', 131,   'Premiere', '604.png'),
    ('605', 'Mambo #5',              'Uncredited', 'WORLD MUSIC', 173,   'Premiere', '605.png'),
    ('606', 'Take on Me',            'Uncredited', 'WORLD MUSIC', 167,   'Premiere', '606.png');

CREATE TEMP TABLE _prex_title(code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL,
                             PRIMARY KEY (code, languageTitle));
INSERT INTO _prex_title SELECT code, 'English', title FROM _prex_track;
INSERT INTO _prex_title VALUES
    ('111', 'Korean',  '증오'),
    ('210', 'Korean',  '러브'),
    ('211', 'Korean',  '꼭'),
    ('217', 'Korean',  '텔미 텔미'),
    ('218', 'Korean',  '상처'),
    ('304', 'English', 'With My Lover'),
    ('304', 'Korean',  '님과 함께'),
    ('305', 'English', 'An Interesting View'),
    ('305', 'Korean',  '서울구경'),
    ('314', 'Korean',  '애수'),
    ('318', 'Korean',  '우리는'),
    ('413', 'Korean',  '뛰어봐'),
    ('414', 'Korean',  '런 투 유'),
    ('601', 'Korean',  'Oops! I Did It Again'),
    ('602', 'Korean',  'Bye Bye Bye'),
    ('603', 'Korean',  'I Need to Know'),
    ('604', 'Korean',  'Let''s Get Loud!'),
    ('605', 'Korean',  'Mambo #5'),
    ('606', 'Korean',  'Take on Me'),
    ('906', 'Korean',  '스타리안'),
    ('909', 'English', 'Guilty Conscience'),
    ('909', 'Korean',  '자책'),
    ('913', 'English', 'Lazenski Can Can'),
    ('913', 'Korean',  '라젠스키 캉캉');

CREATE TEMP TABLE _prex_history(code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
                               PRIMARY KEY (code, versionKey));
INSERT INTO _prex_history
SELECT code, debut, 'INSERT' FROM _prex_track
UNION ALL
SELECT code, 'OBG', 'DELETE' FROM _prex_track WHERE debut = '2nd'
UNION ALL
SELECT code, 'Collection', 'REVIVE' FROM _prex_track WHERE debut = '2nd'
UNION ALL
SELECT code, 'Extra', 'DELETE' FROM _prex_track WHERE debut <> 'Premiere'
UNION ALL
SELECT code, 'Premiere', 'REVIVE' FROM _prex_track WHERE debut <> 'Premiere'
UNION ALL
SELECT code, 'Rebirth', 'DELETE' FROM _prex_track;

CREATE TEMP TABLE _prex_levels(code TEXT PRIMARY KEY, normal TEXT, hard TEXT, crazy TEXT, doubleLevel TEXT);
INSERT INTO _prex_levels VALUES
    ('210', '01', NULL, NULL, NULL),
    ('211', NULL, '05', NULL, '04'),
    ('217', '01', '04', NULL, '04'),
    ('218', '03', '03', NULL, NULL),
    ('314', '02', NULL, NULL, '05'),
    ('601', '02', '05', NULL, '05'),
    ('602', '02', '05', NULL, '04'),
    ('603', '02', '04', NULL, '05'),
    ('604', '03', '03', NULL, '04'),
    ('605', '03', '04', NULL, '05'),
    ('606', '04', '06', NULL, '07');

CREATE TEMP TABLE _prex_slot(key TEXT PRIMARY KEY, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL);
INSERT INTO _prex_slot VALUES
    ('N', 'NORMAL', 'Single'),
    ('H', 'HARD',   'Single'),
    ('C', 'CRAZY',  'Single'),
    ('D', 'DOUBLE', 'Double');

-- Resolve the existing PREX state before changing any histories.
CREATE TEMP TABLE _prex_active AS
WITH charts AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle, cv.internalDescription,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _prex_chain p USING (versionId) JOIN operation o USING (operationId)
), songs AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _prex_chain p USING (versionId) JOIN operation o USING (operationId)
), ratings AS (
    SELECT rv.chartId, rv.chartRatingId,
           row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _prex_chain p USING (versionId)
)
SELECT c.chartId, g.gameIdentifier AS code, e.internalDescription,
       r.chartRatingId, m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
FROM charts e JOIN chart c USING (chartId) JOIN songGameIdentifier g USING (songId)
JOIN songs s ON s.songId = c.songId AND s.distance = 1 AND s.operationTitle <> 'DELETE'
LEFT JOIN ratings q ON q.chartId = c.chartId AND q.distance = 1
LEFT JOIN chartRating r USING (chartRatingId, chartId)
LEFT JOIN mode m USING (modeId) LEFT JOIN difficulty d USING (difficultyId)
WHERE e.distance = 1 AND e.operationTitle <> 'DELETE';

CREATE TEMP TABLE _prex_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _prex_track t JOIN cut c ON c.internalTitle = 'Arcade'
JOIN category cat ON cat.internalTitle = t.categoryTitle
JOIN _prex_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.artistTitle), t.artistTitle
FROM (SELECT DISTINCT artistTitle FROM _prex_track) t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.artistTitle));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _prex_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, 0, ''
FROM _prex_song_ids t JOIN artist a ON lower(a.internalTitle) = lower(t.artistTitle);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier) + row_number() OVER (ORDER BY code), songId, code
FROM _prex_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _prex_song_ids t JOIN songGameIdentifier g USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _prex_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _prex_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _prex_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _prex_song_ids t JOIN songBpm b USING (songId)
UNION ALL
SELECT b.songBpmId, b.songId, v.versionId
FROM songGameIdentifier g JOIN songBpm b USING (songId) JOIN _prex_version v ON v.key = 'PREX'
WHERE (g.gameIdentifier = '304' AND b.bpmMin = 124   AND b.bpmMax = 124)
   OR (g.gameIdentifier = '305' AND b.bpmMin = 160   AND b.bpmMax = 160)
   OR (g.gameIdentifier = '913' AND b.bpmMin = 196.3 AND b.bpmMax = 197.5);

CREATE TEMP VIEW _prex_titles AS
SELECT g.songId, t.languageTitle, t.title, coalesce(s.debutVersionId, v.versionId) AS versionId
FROM _prex_title t JOIN songGameIdentifier g ON g.gameIdentifier = t.code
LEFT JOIN _prex_song_ids s USING (code) JOIN _prex_version v ON v.key = 'PREX'
UNION ALL
-- Preserve the previously inherited English title outside this release.
SELECT g.songId, 'English', 'Mistake', v.versionId
FROM songGameIdentifier g JOIN _prex_version v ON v.key = 'Rebirth'
WHERE g.gameIdentifier = '909';

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.songId, t.languageTitle),
       t.songId, l.languageId, t.title
FROM _prex_titles t JOIN language l ON l.internalTitle = t.languageTitle
WHERE NOT EXISTS (SELECT 1 FROM songTitle s WHERE s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT s.songTitleId, t.songId, s.languageId, t.versionId
FROM _prex_titles t JOIN language l ON l.internalTitle = t.languageTitle
JOIN songTitle s ON s.songId = t.songId AND s.languageId = l.languageId AND s.title = t.title;

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code), songId, '/img/card/' || card, 0
FROM _prex_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _prex_song_ids t JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _prex_version v ON v.key IN ('PREX', 'Rebirth')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'PREX' THEN 'INSERT' ELSE 'DELETE' END
WHERE (g.gameIdentifier IN ('304', '305') AND c.path = '/img/card/' || g.gameIdentifier || '-revive.png')
   OR (g.gameIdentifier = '913' AND c.path = '/img/card/913.png');

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, NULL
FROM _prex_history h JOIN _prex_song_ids t USING (code)
JOIN _prex_version v ON v.key = h.versionKey JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _prex_chart_ids AS
WITH observed AS (
    SELECT t.songId, t.code, k.key AS slot, k.modeTitle, k.labelTitle, t.debutVersionId,
           CASE k.key WHEN 'N' THEN s.normal WHEN 'H' THEN s.hard
                      WHEN 'C' THEN s.crazy WHEN 'D' THEN s.doubleLevel END AS difficultyTitle
    FROM _prex_levels s JOIN _prex_song_ids t USING (code) CROSS JOIN _prex_slot k
)
SELECT *, (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY code, slot) AS chartId
FROM observed WHERE difficultyTitle IS NOT NULL;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _prex_chart_ids;

-- Use ANDAMIRO as the fallback where no chart-specific author is confirmed.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _prex_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex_chart_ids c JOIN _prex_history h USING (code)
JOIN _prex_version v ON v.key = h.versionKey JOIN operation o ON o.internalTitle = h.operationTitle;

-- The PREX 2 pattern shares a distinctive passage with Extra. Reuse that line
-- provisionally for first PREX C1, not the separate Premiere 3 chart.
CREATE TEMP TABLE _prex_monkey AS
SELECT c.chartId
FROM songGameIdentifier g JOIN chart c USING (songId) JOIN chartVersion cv USING (chartId)
JOIN _prex_version v ON v.key = 'PREX 2' AND v.versionId = cv.versionId
JOIN operation o ON o.operationId = cv.operationId AND o.internalTitle = 'INSERT'
JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
WHERE g.gameIdentifier = '916' AND l.internalTitle = 'CRAZY';

UPDATE chartVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
WHERE versionId = (SELECT versionId FROM _prex_version WHERE key = 'PREX 2')
  AND chartId IN (SELECT chartId FROM _prex_monkey);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex_monkey c JOIN _prex_version v ON v.key IN ('PREX', 'Rebirth')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'PREX' THEN 'INSERT' ELSE 'DELETE' END;

CREATE TEMP TABLE _prex_old_tags AS
WITH inherited AS (
    SELECT c.chartId, l.internalTitle AS labelTitle, o.internalTitle AS operationTitle, lv.internalDescription,
           row_number() OVER (PARTITION BY cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _prex_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _prex_chain p USING (versionId)
    JOIN operation o USING (operationId)
)
SELECT chartId, labelTitle, internalDescription
FROM inherited WHERE distance = 1 AND operationTitle <> 'DELETE';

CREATE TEMP TABLE _prex_rating_fix AS
WITH fixes(code, labelTitle, oldLevel, newLevel, restoreInPrex2) AS (
    VALUES
        ('212', 'HARD',  NULL, '06', 0),
        ('911', 'CRAZY', '07', '02', 1),
        ('911', 'DOUBLE', '07', '02', 1),
        ('913', 'CRAZY', '10', '05', 1),
        ('913', 'DOUBLE', '10', '05', 1),
        ('915', 'CRAZY', '05', '01', 0),
        ('922', 'CRAZY', '09', '04', 1)
)
SELECT c.chartId, s.modeTitle, f.newLevel, c.chartRatingId AS oldRatingId, f.restoreInPrex2
FROM fixes f JOIN _prex_active c ON c.code = f.code AND c.difficultyTitle IS f.oldLevel
JOIN _prex_slot s ON s.labelTitle = f.labelTitle
WHERE (s.key = 'D' AND c.modeTitle = 'Double')
   OR EXISTS (SELECT 1 FROM _prex_old_tags t WHERE t.chartId = c.chartId AND t.labelTitle = f.labelTitle);

CREATE TEMP VIEW _prex_ratings AS
WITH early(code, slot, firstLevel, changedIn) AS (
    VALUES
        ('211', 'H', '04', 'Collection'),
        ('218', 'H', '06', 'Collection')
)
SELECT c.chartId, c.modeTitle, coalesce(e.firstLevel, c.difficultyTitle) AS difficultyTitle,
       c.debutVersionId AS versionId
FROM _prex_chart_ids c LEFT JOIN early e USING (code, slot)
UNION ALL
SELECT c.chartId, c.modeTitle, c.difficultyTitle, v.versionId
FROM _prex_chart_ids c JOIN early e USING (code, slot) JOIN _prex_version v ON v.key = e.changedIn
UNION ALL
SELECT c.chartId, 'Single', '01', v.versionId
FROM _prex_monkey c JOIN _prex_version v ON v.key = 'PREX'
UNION ALL
SELECT f.chartId, f.modeTitle, f.newLevel, v.versionId
FROM _prex_rating_fix f JOIN _prex_version v ON v.key = 'PREX';

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId, d.difficultyId),
       c.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, difficultyTitle FROM _prex_ratings) c
JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = c.difficultyTitle
WHERE NOT EXISTS (SELECT 1 FROM chartRating r WHERE r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT f.oldRatingId, f.chartId, v.versionId
FROM _prex_rating_fix f JOIN _prex_version v ON v.key = 'PREX 2'
WHERE f.restoreInPrex2;

DELETE FROM chartRatingVersion
WHERE versionId = (SELECT versionId FROM _prex_version WHERE key = 'PREX')
  AND chartId IN (SELECT chartId FROM _prex_rating_fix);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, c.versionId
FROM _prex_ratings c JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = c.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

-- Clear misleading inherited menu descriptions without changing availability.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex_active c JOIN _prex_version v ON v.key = 'PREX'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE c.code = '516' AND c.internalDescription = 'Presumably this is Xtra Xpert. To check.';

UPDATE chartVersion
SET internalDescription = NULL
WHERE versionId = (SELECT versionId FROM _prex_version WHERE key = 'PREX')
  AND chartId IN (
      SELECT chartId FROM _prex_active
      WHERE code = '911' AND modeTitle = 'Double' AND internalDescription = 'Full Double'
  );

CREATE TEMP VIEW _prex_tag_fix AS
SELECT chartId, 'NORMAL' AS labelTitle, 'INSERT' AS operationTitle, NULL AS internalDescription
FROM _prex_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT chartId, labelTitle, 'DELETE', internalDescription
FROM _prex_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT c.chartId, 'DOUBLE', 'INSERT', NULL
FROM _prex_active c
WHERE c.modeTitle = 'Double' AND NOT EXISTS (
    SELECT 1 FROM _prex_old_tags t WHERE t.chartId = c.chartId AND t.labelTitle = 'DOUBLE'
)
UNION ALL
SELECT t.chartId, t.labelTitle, 'DELETE', t.internalDescription
FROM _prex_old_tags t JOIN _prex_active c USING (chartId)
WHERE c.modeTitle = 'Double' AND t.labelTitle = 'FREESTYLE'
UNION ALL
SELECT chartId, 'CRAZY', 'INSERT', NULL
FROM _prex_active WHERE code = '516' AND internalDescription = 'Presumably this is Xtra Xpert. To check.';

CREATE TEMP VIEW _prex_tags AS
SELECT c.chartId,
       CASE WHEN (c.code = '211' AND c.slot = 'H') OR (c.slot = 'N' AND t.debut IN ('2nd', 'OBG'))
            THEN 'EASY' ELSE c.labelTitle END AS labelTitle,
       CASE WHEN c.slot = 'D' THEN v.versionId ELSE c.debutVersionId END AS versionId,
       'INSERT' AS operationTitle, NULL AS internalDescription
FROM _prex_chart_ids c JOIN _prex_song_ids t USING (code) JOIN _prex_version v ON v.key = 'PREX'
UNION ALL
SELECT c.chartId, 'HARD', v.versionId, 'INSERT', NULL
FROM _prex_chart_ids c JOIN _prex_version v ON v.key = 'Collection'
WHERE c.code = '211' AND c.slot = 'H'
UNION ALL
SELECT c.chartId, 'EASY', v.versionId, 'DELETE', NULL
FROM _prex_chart_ids c JOIN _prex_version v ON v.key = 'Collection'
WHERE c.code = '211' AND c.slot = 'H'
UNION ALL
SELECT c.chartId, 'CRAZY', v.versionId, CASE v.key WHEN 'PREX' THEN 'INSERT' ELSE 'DELETE' END, NULL
FROM _prex_monkey c JOIN _prex_version v ON v.key IN ('PREX', 'Rebirth')
UNION ALL
SELECT c.chartId, 'NORMAL', v.versionId, 'INSERT', NULL
FROM _prex_chart_ids c JOIN _prex_song_ids t USING (code)
JOIN _prex_version v ON v.key = 'PREX'
WHERE c.slot = 'N' AND t.debut IN ('2nd', 'OBG')
UNION ALL
SELECT c.chartId, 'EASY', v.versionId, 'DELETE', NULL
FROM _prex_chart_ids c JOIN _prex_song_ids t USING (code) JOIN _prex_version v ON v.key = 'PREX'
WHERE c.slot = 'N' AND t.debut IN ('2nd', 'OBG')
UNION ALL
SELECT f.chartId, f.labelTitle, v.versionId, f.operationTitle, NULL
FROM _prex_tag_fix f JOIN _prex_version v ON v.key = 'PREX'
UNION ALL
-- Restore inherited labels at the next release so later revivals stay unchanged.
SELECT f.chartId, f.labelTitle, v.versionId,
       CASE f.operationTitle WHEN 'INSERT' THEN 'DELETE' ELSE 'INSERT' END, f.internalDescription
FROM _prex_tag_fix f JOIN _prex_version v ON v.key = 'Rebirth'
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel cl JOIN label l USING (labelId) JOIN chartLabelVersion e USING (chartLabelId)
    WHERE cl.chartId = f.chartId AND l.internalTitle = f.labelTitle AND e.versionId = v.versionId
);

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, l.labelId),
       t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _prex_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, t.internalDescription
FROM _prex_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = t.chartId
JOIN operation o ON o.internalTitle = t.operationTitle;

DROP VIEW _prex_tags;
DROP VIEW _prex_tag_fix;
DROP VIEW _prex_ratings;
DROP TABLE _prex_rating_fix;
DROP TABLE _prex_old_tags;
DROP TABLE _prex_monkey;
DROP TABLE _prex_chart_ids;
DROP VIEW _prex_titles;
DROP TABLE _prex_song_ids;
DROP TABLE _prex_active;
DROP TABLE _prex_slot;
DROP TABLE _prex_levels;
DROP TABLE _prex_history;
DROP TABLE _prex_title;
DROP TABLE _prex_track;
DROP TABLE _prex_chain;
DROP TABLE _prex_version;

COMMIT;
