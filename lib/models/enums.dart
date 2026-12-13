/// How the dreamer felt (spec §3.1). Stored by index, so only append.
enum Mood { veryNegative, negative, neutral, positive, veryPositive }

/// Where a dream came from (spec §3.1). Stored by name.
enum DreamSource { app, importKeep, importJson, importBackup }

enum AttachmentKind { sketch, photo }

enum TagKind { tag, dreamSign }
