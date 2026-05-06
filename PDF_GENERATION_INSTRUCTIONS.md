# PDF Generation Instructions

This document provides multiple ways to convert the documentation to PDF format.

## Option 1: Using Online HTML to PDF Tools (Easiest)

1. Open `DAO_VALIDATORS_GUIDE.html` in your browser
2. Use your browser's Print function (Ctrl+P or Cmd+P)
3. Select "Save as PDF" from printer options
4. Save as `DAO_VALIDATORS_GUIDE.pdf`

**Browsers tested:**
- Chrome/Chromium ✓
- Firefox ✓
- Edge ✓
- Safari ✓

## Option 2: Using Node.js & Puppeteer (Recommended for automation)

### Install dependencies:
```bash
npm install -g puppeteer-cli
# or
npm install puppeteer
```

### Convert to PDF:
```bash
# Using puppeteer-cli
puppeteer print DAO_VALIDATORS_GUIDE.html --pdf --outFile DAO_VALIDATORS_GUIDE.pdf

# Or using Node script below
node convert-to-pdf.js
```

### Create `convert-to-pdf.js`:
```javascript
const puppeteer = require('puppeteer');
const path = require('path');

(async () => {
  const browser = await puppeteer.launch();
  const page = await browser.newPage();
  
  const htmlPath = 'file://' + path.resolve('./DAO_VALIDATORS_GUIDE.html');
  await page.goto(htmlPath, { waitUntil: 'networkidle2' });
  
  await page.pdf({
    path: 'DAO_VALIDATORS_GUIDE.pdf',
    format: 'A4',
    margin: { top: '20mm', right: '20mm', bottom: '20mm', left: '20mm' }
  });
  
  await browser.close();
  console.log('PDF generated: DAO_VALIDATORS_GUIDE.pdf');
})();
```

## Option 3: Using Python (Alternative)

### Install dependencies:
```bash
pip install weasyprint
```

### Convert with weasyprint:
```bash
weasyprint DAO_VALIDATORS_GUIDE.html DAO_VALIDATORS_GUIDE.pdf
```

## Option 4: Using wkhtmltopdf

### Install:
```bash
# Windows (with Chocolatey)
choco install wkhtmltopdf

# macOS (with Homebrew)
brew install --cask wkhtmltopdf

# Linux (Ubuntu/Debian)
sudo apt-get install wkhtmltopdf
```

### Convert:
```bash
wkhtmltopdf DAO_VALIDATORS_GUIDE.html DAO_VALIDATORS_GUIDE.pdf
```

## Verification

After creating the PDF, verify:
1. All pages are included (9 sections)
2. Table of contents links work (if supported by PDF viewer)
3. Images/diagrams render correctly
4. Code blocks are properly formatted
5. Colors are preserved (if color PDF desired)

## Troubleshooting

**PDF is blank or partially rendered:**
- Ensure you're using the full file path
- Try with a different tool
- Check that HTML file has no corruption

**Large file size:**
- This is normal - includes detailed documentation with styling
- Typical size: 800KB - 2MB

**Missing formatting:**
- Browser print with "Print backgrounds" enabled
- Use Puppeteer for consistent formatting

**Need grayscale for printing:**
- In browser print dialog, select "Print in Black and White"
- Or use wkhtmltopdf: `wkhtmltopdf --grayscale DAO_VALIDATORS_GUIDE.html DAO_VALIDATORS_GUIDE.pdf`

## File Locations

- HTML Source: `./DAO_VALIDATORS_GUIDE.html`
- Output PDF: `./DAO_VALIDATORS_GUIDE.pdf` (after conversion)
- Alternative Markdown: `./DAO_VALIDATORS_GUIDE.md` (if available)
