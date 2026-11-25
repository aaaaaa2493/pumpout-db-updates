-- Iteration 06: complete the arcade PREX 3 catalog after 00–05.
-- Pump Haven ratings and mix appearances:
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Premiere 3 / PREX 3 chart table: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- PREX 3 mode and Nightmare display: https://m.namu.moe/w/펌프%20잇%20업%20THE%20PREX%203#s-2.5
-- Half-Double recordings: https://youtu.be/8M6vQIYSfXs, https://youtu.be/OYzZkZvaik8,
-- https://youtu.be/u7gp_scAd20, https://youtu.be/WlCUpZ1BoPU, https://youtu.be/sCNSw-ZruZw
-- Come to Me Nightmare: https://m.namu.moe/w/Come%20to%20Me
-- Come Back to Me's PREX 3 patterns: https://web.archive.org/web/20060716060929/http://stageclear.net/data_prex3.htm
-- Vook's original Rebirth Half-Double later became Zero Another Freestyle: https://d.namu.moe/w/Vook#s-3.2
-- Apply once after 05: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _prex3_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _prex3_release VALUES
    ('Premiere 3', 'The Premiere 3', 'default'),
    ('PREX 3',     'The Prex 3',     'default'),
    ('Exceed',     'Exceed',         'default');

CREATE TEMP TABLE _prex3_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
INSERT INTO _prex3_version
SELECT r.key, v.versionId
FROM _prex3_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle;

CREATE TEMP TABLE _prex3_new_chart(
    code TEXT NOT NULL, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL,
    difficultyTitle TEXT NOT NULL, debut TEXT NOT NULL, PRIMARY KEY (code, labelTitle)
);
INSERT INTO _prex3_new_chart VALUES
    ('507', 'NORMAL',      'Single',      '02', 'PREX 3'),
    ('507', 'HARD',        'Single',      '04', 'PREX 3'),
    ('805', 'HALF-DOUBLE', 'Half-Double', '05', 'Premiere 3'),
    ('806', 'HALF-DOUBLE', 'Half-Double', '04', 'Premiere 3'),
    ('809', 'HALF-DOUBLE', 'Half-Double', '04', 'Premiere 3'),
    ('814', 'HALF-DOUBLE', 'Half-Double', '05', 'Premiere 3'),
    ('818', 'HALF-DOUBLE', 'Half-Double', '06', 'Premiere 3');

CREATE TEMP TABLE _prex3_chart_ids AS
SELECT n.*, g.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY n.code, n.labelTitle) AS chartId
FROM _prex3_new_chart n JOIN songGameIdentifier g ON g.gameIdentifier = n.code;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _prex3_chart_ids;

-- Use ANDAMIRO as the fallback where no chart-specific author is confirmed.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _prex3_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prex3_chart_ids c JOIN _prex3_version v ON v.key IN (c.debut, 'Exceed')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Exceed' THEN 'DELETE' ELSE 'INSERT' END;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId),
       c.chartId, m.modeId, d.difficultyId
FROM _prex3_chart_ids c
JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = c.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, v.versionId
FROM _prex3_chart_ids c JOIN chartRating r USING (chartId)
JOIN _prex3_version v ON v.key = c.debut;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY c.chartId),
       c.chartId, l.labelId
FROM _prex3_chart_ids c JOIN label l ON l.internalTitle = c.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _prex3_chart_ids c JOIN chartLabel cl USING (chartId)
JOIN _prex3_version v ON v.key = c.debut
JOIN operation o ON o.internalTitle = 'INSERT';

-- Keep the original Vook Half-Double in PREX 3. The second record has the
-- PREMIERE 2 label in Infinity; leave its earlier and side-branch events intact.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'PREMIERE 2'
JOIN _prex3_version v ON v.key = 'PREX 3'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE g.gameIdentifier = '735';

-- Both charts are already active in PREX 3. Exceed's rating identifies each chart,
-- but the Nightmare skull display in PREX 3 needs its own unnumbered rating.
CREATE TEMP TABLE _prex3_rating_fix(
    code TEXT PRIMARY KEY, chartId INTEGER NOT NULL, modeId INTEGER NOT NULL, targetLevel TEXT NOT NULL
);
WITH fixes(code, labelTitle, modeTitle, exceedLevel, targetLevel) AS (
    VALUES
        ('212', 'HARD',      'Single', '06', '06'),
        ('826', 'NIGHTMARE', 'Double', '12', '??')
)
INSERT INTO _prex3_rating_fix
SELECT f.code, c.chartId, m.modeId, f.targetLevel
FROM fixes f JOIN songGameIdentifier g ON g.gameIdentifier = f.code
JOIN chart c USING (songId)
JOIN chartRating r USING (chartId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = f.modeTitle
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = f.exceedLevel
JOIN chartRatingVersion rv USING (chartId, chartRatingId)
JOIN _prex3_version x ON x.key = 'Exceed' AND x.versionId = rv.versionId
JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = f.labelTitle;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY f.chartId),
       f.chartId, f.modeId, d.difficultyId
FROM _prex3_rating_fix f JOIN difficulty d ON d.internalTitle = f.targetLevel
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, f.chartId, v.versionId
FROM _prex3_rating_fix f JOIN difficulty d ON d.internalTitle = f.targetLevel
JOIN chartRating r ON r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
JOIN _prex3_version v ON v.key = 'PREX 3';

-- Reuse the title rows already attached to these songs in Exceed.
WITH titles(code, languageTitle) AS (
    VALUES
        ('318', 'Korean'),
        ('413', 'Korean'),
        ('414', 'Korean'),
        ('821', 'Korean'),
        ('906', 'Korean'),
        ('913', 'English'),
        ('913', 'Korean')
)
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM titles s JOIN songGameIdentifier g ON g.gameIdentifier = s.code
JOIN songTitleVersion t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = s.languageTitle
JOIN _prex3_version x ON x.key = 'Exceed' AND x.versionId = t.versionId
JOIN _prex3_version v ON v.key = 'PREX 3';

-- Radetzky Can Can uses the same BPM range and existing card as in Exceed.
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songBpmVersion b JOIN songGameIdentifier g USING (songId)
JOIN _prex3_version x ON x.key = 'Exceed' AND x.versionId = b.versionId
JOIN _prex3_version v ON v.key = 'PREX 3'
WHERE g.gameIdentifier = '913';

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _prex3_version v ON v.key = 'PREX 3'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE g.gameIdentifier = '913' AND c.path = '/img/card/913.png';

DROP TABLE _prex3_rating_fix;
DROP TABLE _prex3_chart_ids;
DROP TABLE _prex3_new_chart;
DROP TABLE _prex3_version;
DROP TABLE _prex3_release;

COMMIT;
