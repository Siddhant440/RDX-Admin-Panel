# Firebase Storage browser image access

The Storage rules allow reads from `menu_item_images`, but browser downloads
also require a bucket-level CORS configuration. Apply it once from the
repository root after installing and authenticating the Google Cloud CLI:

```powershell
gcloud storage buckets update gs://rdx-restaurant-3ca6c.firebasestorage.app --cors-file=rdx-functions\storage.cors.json
```

This permits cross-origin `GET` requests only; it does not grant upload or
delete access. The wildcard origin supports local development and deployed
admin clients. For a production-only setup, replace `*` in
`storage.cors.json` with the exact admin app origins before applying it.

Firebase CLI Storage Rules deployment does not apply bucket CORS settings.
