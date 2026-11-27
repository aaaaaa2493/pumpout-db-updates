-- Iteration 19: restore the original arcade 1st Dance Floor catalog.
-- Release catalog and stage selection: https://yuuto.kr/w/펌프_잇_업_The_1st_Dance_Floor/수록곡
-- Chart archive: https://web.archive.org/web/20080414185016id_/http://www.stageclear.net:80/data_1st.htm
-- Funky Tonight in Easy and Hard: https://youtu.be/ZK-jn77RPZs?t=325 and https://youtu.be/uGqLkfw5_co?t=15
-- Nonstop Remix levels: https://youtu.be/hv8p7Nvm-SE?t=15
-- Apply once after 18: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _first_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
WITH releases(key, mixTitle) AS (
    VALUES
        ('1st',        'The 1st Dance Floor'),
        ('2nd',        '2nd Ultimate Remix'),
        ('Collection', 'The Collection')
)
INSERT INTO _first_version
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _first_chart_fixes AS
WITH fixes(code, chartId) AS (
    VALUES
        ('109',   149),
        ('112',   154),
        ('112',   158),
        ('117', 10672),
        ('118', 10673)
)
SELECT f.*
FROM fixes f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code;

-- Another Truth has only Easy and Hard in 1st. Iteration 18 already gives
-- 2nd its own Double and preserves the surviving Double line in O.B.G.
DELETE FROM chartVersion
WHERE versionId = (SELECT versionId FROM _first_version WHERE key = '1st')
  AND chartId IN (SELECT chartId FROM _first_chart_fixes WHERE chartId = 154);

-- Keep the previous effective rating on the inactive chart in 2nd.
UPDATE chartRatingVersion
SET versionId = (SELECT versionId FROM _first_version WHERE key = '2nd')
WHERE versionId = (SELECT versionId FROM _first_version WHERE key = '1st')
  AND chartId IN (SELECT chartId FROM _first_chart_fixes WHERE chartId = 154);

-- Funky Tonight shares its Hard pattern with Easy in 1st only.
INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) + 1 FROM chartLabel), f.chartId, l.labelId
FROM _first_chart_fixes f JOIN label l ON l.internalTitle = 'EASY'
WHERE f.code = '109';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _first_chart_fixes f JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'EASY'
JOIN _first_version v ON v.key = '1st' OR (f.code = '109' AND v.key = '2nd')
JOIN operation o ON o.internalTitle = CASE v.key WHEN '1st' THEN 'INSERT' ELSE 'DELETE' END
WHERE f.chartId IN (149, 158);

-- The 2nd and O.B.G. boundaries for this Easy/Normal label are already set.
DELETE FROM chartLabelVersion
WHERE versionId = (SELECT versionId FROM _first_version WHERE key = '1st')
  AND chartLabelId IN (
      SELECT cl.chartLabelId
      FROM _first_chart_fixes f JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
      WHERE f.chartId = 158 AND l.internalTitle = 'NORMAL'
  );

CREATE TEMP TABLE _first_remix_ratings AS
WITH levels(code, level) AS (
    VALUES
        ('117', '05'),
        ('118', '07')
)
SELECT f.chartId, m.modeId, d.difficultyId
FROM levels x JOIN _first_chart_fixes f USING (code)
JOIN mode m ON m.internalTitle = 'Single'
JOIN difficulty d ON d.internalTitle = x.level;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY r.chartId),
       r.chartId, r.modeId, r.difficultyId
FROM _first_remix_ratings r;

-- Keep the old ratings from 2nd onward, including the Collection revivals.
INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT rv.chartRatingId, rv.chartId, second.versionId
FROM chartRatingVersion rv JOIN _first_remix_ratings r USING (chartId)
JOIN _first_version first ON first.key = '1st' AND first.versionId = rv.versionId
JOIN _first_version second ON second.key = '2nd';

UPDATE chartRatingVersion
SET chartRatingId = (
    SELECT cr.chartRatingId
    FROM _first_remix_ratings r JOIN chartRating cr USING (chartId, modeId, difficultyId)
    WHERE r.chartId = chartRatingVersion.chartId
)
WHERE versionId = (SELECT versionId FROM _first_version WHERE key = '1st')
  AND chartId IN (SELECT chartId FROM _first_remix_ratings);

-- Hatred remains unavailable in 2nd through SE even though the title carries forward.
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM songGameIdentifier g JOIN songTitleVersion t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = 'Korean'
JOIN _first_version src ON src.key = 'Collection' AND src.versionId = t.versionId
JOIN _first_version v ON v.key = '1st'
WHERE g.gameIdentifier = '111';

DROP TABLE _first_remix_ratings;
DROP TABLE _first_chart_fixes;
DROP TABLE _first_version;

COMMIT;
