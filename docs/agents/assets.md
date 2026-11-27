# Assets

Read when: making, adding, changing or uploading images, sounds, models or any other asset, including through Studio MCP. The rules in [AGENTS.md](../../AGENTS.md) still apply.

Asphalt uploads the images, sounds and published Blender models that code references, including every UI image, and generates modules of their asset IDs.

## Files and IDs

- Put images in `assets/images` and sounds in `assets/sounds`. Name files and folders in PascalCase because they become keys: `assets/images/Icons/Coin.png` is `Images.Icons.Coin`. Keep extensions lowercase; Asphalt skips files such as `Coin.PNG`.
- Read IDs from the generated modules and never hardcode them: `local Images = require(ReplicatedStorage.Assets.Images)`, then `icon.Image = Images.Icons.Coin`.
- For another kind of asset, add an `[inputs.<Name>]` entry to `asphalt.toml` with `output_path = "src/shared/Assets"`.

## Generating images

- When the user asks for images (icons, concepts or other missing art), generate them with the `codex-image` plugin (project settings pin `gpt-6.1-terra` at high effort): `generate`, or `edit` for an existing image. In Codex, use its built-in image generation and copy the results into `codex-images/`. The request covers retries, so regenerate rejected images without asking. Work in bulk: ask for several images per run and start independent runs in parallel as background commands, rather than one image per run. Name each output file in the prompt, under the Git-ignored `codex-images/` folder; unnamed results get timestamped names that parallel runs can overwrite.
- Match the game's existing style: pass its current icons or art as references (`--ref`, up to 5) and keep one style across a set.
- When neither the user nor the game sets a style, make icons stylized, minimalist and high contrast: a bold, readable silhouette, few colors and little detail. Avoid the overdetailed, glossy or cartoony look image models default to.
- An image that code recolors, animates or overlays with a gradient (a holo shine, rarity colors) is white, with grey only for shading, on a transparent background; color it with `ImageColor3` or `UIGradient`.
- Particle and overlay art with soft edges (smoke, fire, sparks, glass) is generated on pure black, as a strict grid when it has frames, and converted with `python scripts/prepare-sprites.py <source>=<target>:<mode>:<grid>:<size>`; the script's header lists the modes. It writes straight into `assets/images`, so skip `prepare-images.ps1` for these.
- UI images have transparent backgrounds. View every result and apply the moderation rules below, then move it in with `./scripts/prepare-images.ps1 <files or folders> -Destination assets/images/<Folder>`: it clears the faint stray pixels image models leave around shapes without touching edges or colors, and keeps every size and aspect ratio, shrinking only images of 8000 px or more on a side, which Open Cloud rejects. Skip it for images whose soft glow or fade must reach full transparency. Keep concepts and rejected images in `codex-images/`, since Asphalt uploads everything in `assets/`.

## Sounds

- Roblox moderates loud, clipping or harsh audio as Disruptive Audio and can restrict the account that uploaded it. Add sounds as `.wav`, `.mp3` or `.flac` exports, then run `./scripts/prepare-audio.ps1`. It softens sounds with harsh high frequencies, normalizes loudness to -20 LUFS with true peak at most -3 dBTP, and replaces each source with an `.ogg`, so keep original recordings outside `assets/sounds`. It also re-encodes any `.ogg` that is too loud; an `.ogg` within the limits is left as is. Only `.ogg` files are uploaded.
- Control loudness in game with `Sound.Volume`, never by uploading louder files.

## Moderation-safe assets only

Roblox moderates every upload and can ban the account that uploaded it. Never make, add or propose an image, texture, sound or model that shows or suggests:

- sexual or romantic content: nudity, underwear or revealing outfits, emphasized breasts, buttocks or groin, suggestive poses or expressions, kissing, innuendo;
- blood, gore, wounds, dismemberment, corpses, torture or self-harm;
- drugs, alcohol, tobacco or vaping;
- hate or extremist symbols, slurs, or profanity in text or speech;
- real people, brands, logos, or copyrighted characters, art or music;
- links, QR codes, personal information or text that points players off Roblox.

Rule these out up front in whatever describes or builds the asset, such as fully clothed characters with non-sexualized proportions and no blood. Before every upload, check every new or changed file yourself: view each image, view a render of each model, and check each sound's source, lyrics and speech. Regenerate or delete anything doubtful; never upload it. The same rules apply to any other upload, such as Studio MCP's `upload_image`.

## Uploading

- Upload with `./scripts/sync-assets.ps1`, never bare `asphalt sync` (project settings deny it). It refuses to upload while any sound is not `.ogg` or is above -19 LUFS or -2 dBTP, then runs `asphalt sync`, which uploads new or changed files and rewrites `asphalt.lock.toml` and the modules in `src/shared/Assets`. Commit all of them; `check.ps1` runs the same audio check and fails until assets are synced.
- Upload images and sounds after moderation checks unless the user asks to approve them first. For models, follow the explicit approval rule below. If the user asks to approve each batch, list its files and wait for their go-ahead. Asphalt uploads everything new or changed under `assets/`, so keep files outside it until they are ready for the approved batch.
- Before the first sync, set `[creator]` in `asphalt.toml` to the user or group that owns the game. Asphalt needs an [Open Cloud API key](https://create.roblox.com/dashboard/credentials) for that creator with `asset:read` and `asset:write`, in the `ASPHALT_API_KEY` environment variable or a Git-ignored `.env` file at the project root (`ASPHALT_API_KEY=...`). Never commit the key, and never read or edit `.env` (project settings deny it).
- `asphalt sync studio` writes paths that only work in your own Studio. Run `./scripts/sync-assets.ps1` before committing.

## Blender models

Blender models are opt-in. Use Blender only when the user names it; ignore Blender for any other request related to 3D assets. When they do, read [blender.md](blender.md) before starting. Models are only exported and stored under `blender/`; publish one to Roblox or bring it into Studio only when the user explicitly asks.
