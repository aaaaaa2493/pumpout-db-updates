-- Iteration 20: remove the remaining chart of I'll Give You All My Love
-- when the song is removed in XX v1.00.1.
-- Apply once after 19: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, chartDelete.operationId, NULL
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN songVersion sv USING (songId) JOIN version v USING (versionId)
JOIN mix m USING (mixId)
JOIN operation songDelete ON songDelete.operationId = sv.operationId AND songDelete.internalTitle = 'DELETE'
JOIN operation chartDelete ON chartDelete.internalTitle = 'DELETE'
WHERE g.gameIdentifier = 'B13' AND c.chartId = 3518
  AND m.internalTitle = 'XX' AND v.internalTitle = 'v1.00.1';

COMMIT;
