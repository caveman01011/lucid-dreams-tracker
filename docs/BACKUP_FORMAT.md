# Dreams JSON format (v1)

The open format used by **Export dreams as JSON**, by `dreams.json` inside a
**Full backup (.zip)**, and by **Import ▸ Dreams JSON** (spec §4.4, §4.5,
blueprint §6.3). Other tools can write it to bring dreams into the app.

```json
{
  "app": "lucid-dreams-tracker",
  "formatVersion": 1,
  "exportedAt": "2026-12-13T10:58:00Z",
  "dreams": [
    {
      "id": "0b1d…",
      "dreamDate": "2026-12-13",
      "createdAt": "2026-12-13T06:42:10Z",
      "updatedAt": "2026-12-13T06:50:02Z",
      "title": "Flying over the old school",
      "body": "…",
      "isLucid": true, "lucidity": 3, "vividness": 4, "mood": "positive",
      "isNightmare": false, "isRecurring": false, "isFavorite": true,
      "tags": ["flying", "school"], "dreamSigns": [],
      "recordings": [
        {
          "id": "…",
          "file": "media/recordings/2026/12/….m4a",
          "fileName": "dream_2026-12-13_0642_1.m4a",
          "mimeType": "audio/mp4",
          "durationMs": 83000,
          "sizeBytes": 664000,
          "createdAt": "2026-12-13T06:42:10Z",
          "included": true,
          "transcript": null
        }
      ],
      "attachments": []
    }
  ]
}
```

## Fields

| Field | Required | Notes |
|---|---|---|
| `app` | yes | Always `lucid-dreams-tracker`. |
| `formatVersion` | yes | `1`. Files with a higher version are refused with an "update the app" message. |
| `dreams[].id` | recommended | Kept on import when free, and used to spot duplicates. |
| `dreamDate` | recommended | `YYYY-MM-DD`, the wake-up date. Falls back to the local date of `createdAt`. |
| `createdAt`, `updatedAt` | recommended | ISO-8601. Unix seconds/ms/µs are accepted too. |
| `title`, `body` | one of them | Plain text. |
| `mood` | no | `veryNegative`, `negative`, `neutral`, `positive`, `veryPositive`. |
| `lucidity` | no | 0–5. |
| `vividness` | no | 1–5. |
| `tags` | no | Strings; trimmed, lowercased and deduplicated on import. |
| `recordings[].file` | no | Path inside the backup ZIP. |
| `recordings[].included` | no | `false` in a plain JSON export: the audio isn't inside a `.json`. |

## Audio

- A `.json` export lists voice notes but can't contain them. Importing it
  creates the dreams with "Audio not included" placeholders.
- A backup `.zip` holds `dreams.json` plus `media/recordings/YYYY/MM/<id>.m4a`.
  Importing it restores everything. Importing a backup ZIP after a JSON
  import of the same dreams fills in the missing audio (matched by
  recording `id`).
- Voice notes are AAC in `.m4a` (`audio/mp4`) and play in any standard
  player.
