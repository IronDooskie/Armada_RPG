
const fs = require("fs");
const path = require("path");

// Find the project's shared Assets/Textures folder.
const assetsFolder = path.join(__dirname, "Assets");
const texturesFolder = path.join(assetsFolder, "Textures");

// SAFETY: Start with a preview. Nothing will be changed yet.
const DRY_RUN = false;

if (!fs.existsSync(assetsFolder)) {
    console.error("ERROR: Couldn't find the Assets folder.");
    process.exit(1);
}

if (!fs.existsSync(texturesFolder)) {
    console.error("ERROR: Couldn't find Assets/Textures.");
    process.exit(1);
}

function findGltfFiles(folder) {
    let results = [];

    for (const item of fs.readdirSync(folder, { withFileTypes: true })) {
        const fullPath = path.join(folder, item.name);

        if (item.isDirectory()) {
            results = results.concat(findGltfFiles(fullPath));
        } else if (item.isFile() && item.name.toLowerCase().endsWith(".gltf")) {
            results.push(fullPath);
        }
    }

    return results;
}

const gltfFiles = findGltfFiles(assetsFolder);

let changed = 0;
let unchanged = 0;
let missing = 0;

console.log(`Found ${gltfFiles.length} GLTF files.\n`);

for (const gltfFile of gltfFiles) {
    let model;

    try {
        model = JSON.parse(fs.readFileSync(gltfFile, "utf8"));
    } catch (error) {
        console.log(`SKIPPED (couldn't read JSON): ${gltfFile}`);
        continue;
    }

    let modelChanged = false;

    for (const image of model.images || []) {
        if (typeof image.uri !== "string") continue;

        // Leave embedded images and web URLs alone.
        if (
            image.uri.startsWith("data:") ||
            image.uri.startsWith("http:") ||
            image.uri.startsWith("https:")
        ) continue;

        const filename = path.basename(image.uri);
        const sharedTexture = path.join(texturesFolder, filename);

        if (!fs.existsSync(sharedTexture)) {
            // The image may already be beside the model.
            const localTexture = path.resolve(path.dirname(gltfFile), image.uri);

            if (!fs.existsSync(localTexture)) {
                console.log(`MISSING TEXTURE: ${image.uri}`);
                missing++;
            }

            continue;
        }

        const correctedPath = path.relative(
            path.dirname(gltfFile),
            sharedTexture
        ).split(path.sep).join("/");

        if (image.uri !== correctedPath) {
            console.log(`${path.relative(assetsFolder, gltfFile)}:`);
            console.log(`  ${image.uri} -> ${correctedPath}`);

            image.uri = correctedPath;
            modelChanged = true;
        }
    }

    if (modelChanged) {
        changed++;

        if (!DRY_RUN) {
            fs.writeFileSync(
                gltfFile,
                JSON.stringify(model, null, 2) + "\n",
                "utf8"
            );
        }
    } else {
        unchanged++;
    }
}

console.log("\n--- SUMMARY ---");
console.log(`Models scanned: ${gltfFiles.length}`);
console.log(`Models needing changes: ${changed}`);
console.log(`Models unchanged: ${unchanged}`);
console.log(`Missing textures: ${missing}`);

if (DRY_RUN) {
    console.log("\nPREVIEW ONLY: No files were changed.");
    console.log("If the preview looks correct, we can apply the changes.");
}
