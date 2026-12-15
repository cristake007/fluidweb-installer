# File field metadata contract v1

FluidWeb describes files as references, not binary values in dynamic entity
columns. The core `file`, `files`, `image`, and `images` types use
`storage.kind=file` and the zero-column `file_reference` strategy. Their
single/multiple cardinality and file/image content boundary are part of the
field type definition.

The semantic source of truth is the final resolved field's `file` object:

```json
{
  "contractVersion": 1,
  "cardinality": "multiple",
  "contentKind": "file",
  "provider": "default",
  "ownership": "owned",
  "access": "private",
  "preview": "file",
  "policy": {
    "mimeTypes": ["application/pdf"],
    "extensions": ["pdf"],
    "maxFileSize": 5000000,
    "maxCount": 4
  }
}
```

Database-owned definitions persist this object at
`metadata_field.settings.file`; resolution lifts it to the canonical field
property. MIME values are trimmed, lowercased, de-duplicated, sorted, and
syntax-checked. Extensions are lowercase without a leading dot, de-duplicated,
sorted, and syntax-checked. `maxFileSize` is a positive integer no larger than
5 TiB. `maxCount` is a positive integer no larger than 10,000 and is permitted
only for multiple fields. Image types reject non-`image/*` MIME policy and
retain an explicit `contentKind=image` boundary even when allow-lists are
empty.

`provider` resolves through `FileStorageProviderRegistry`. Providers expose
only declarative identity and supported ownership, access, and preview
vocabularies. The core `default` key is a deferred platform reference provider;
it is not a local/S3/MinIO adapter. Unknown keys and executable/runtime
properties fail validation. Extensions may contribute descriptors through
`FileStorageProviderInterface`, but adapter lifecycle and file I/O remain
future work.

Ownership values distinguish record/field-owned references from `shared` and
`external` references. They are lifecycle intent only: this contract does not
delete content or garbage-collect orphans. Access values (`private`,
`restricted`, and `public-intent`) are also intent only. In particular,
`public-intent` does not create a public URL or grant access; Gate 6/runtime ACL
enforcement remains authoritative.

Preview values (`none`, `file`, and `image`) and field presentation keys are
capability hints for later consumers. They do not implement decoding,
thumbnailing, transformations, endpoints, or UI. The storage strategy owns no
physical attributes, so create, rename, rebuild, drift validation, and delete
never invent a binary/blob/reference column. Metadata deletion remains
destructive-approval gated because a later reference runtime may hold values.

Ordinary same-type field updates preserve omitted file metadata. Supplying a
complete `file` object replaces it after validation; supplying `file: null`
resets it to deterministic type defaults. All validation occurs before the
metadata transaction or schema mutation begins.
