const colorBox = document.getElementById("colorBox");
const colorCode = document.getElementById("colorCode");
const generateBtn = document.getElementById("generateBtn");

function generateColor() {
    const randomColor = "#" + Math.floor(
        Math.random() * 16777215
    ).toString(16).padStart(6, "0");

    colorPicker.value = randomColor;
    colorBox.style.backgroundColor = randomColor;
    colorCode.textContent = randomColor;
}

generateBtn.addEventListener("click", generateColor);

const copyBtn = document.getElementById("copyBtn");

copyBtn.addEventListener("click", async () => {
    const hex = colorCode.textContent;

    try {
        await navigator.clipboard.writeText(hex);

        copyBtn.textContent = "Copied!";

        setTimeout(() => {
            copyBtn.textContent = "Copy HEX";
        }, 1200);

    } catch (error) {
        copyBtn.textContent = "Copy failed";
    }
});

const colorPicker = document.getElementById("colorPicker");

colorPicker.addEventListener("input", () => {
    const selectedColor = colorPicker.value;

    colorBox.style.backgroundColor = selectedColor;
    colorCode.textContent = selectedColor;
});

const paletteBtn = document.getElementById("paletteBtn");
const paletteContainer = document.getElementById("paletteContainer");

function generatePalette() {
    paletteContainer.innerHTML = "";

    for (let i = 0; i < 5; i++) {
        const color = "#" + Math.floor(
            Math.random() * 16777216
        ).toString(16).padStart(6, "0");

        const item = document.createElement("div");
        item.className = "palette-item";

        const swatch = document.createElement("div");
        swatch.className = "palette-swatch";
        swatch.style.backgroundColor = color;

        const code = document.createElement("p");
        code.textContent = color;

        item.appendChild(swatch);
        item.appendChild(code);

        paletteContainer.appendChild(item);
    }
}

paletteBtn.addEventListener("click", generatePalette);

