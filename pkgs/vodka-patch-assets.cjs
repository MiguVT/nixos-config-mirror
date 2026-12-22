'use strict';

// Patch the prebuilt VODKA launcher for NixOS and WebKitGTK:
//  - Linux libs/WebKitGTK 2.54 collapse the onboarding card because
//    `container-type: inline-size` is applied to a content-sized flex item.
//  - The release hardcodes FHS helper paths (/usr/bin/realpath, /usr/bin/xdg-open,
//    /bin/bash, /usr/bin/nvidia-smi) that do not exist on NixOS.
//
// The frontend assets are embedded in the ELF as brotli-compressed slices
// indexed by Rust static data and relocations, so update the CSS in place and
// rewrite the compressed slice/length metadata. All path replacements keep the
// exact byte length of the original string literal.

const fs = require('fs');
const zlib = require('zlib');

const file = process.argv[2];
if (!file) {
  console.error('usage: vodka-patch-assets.cjs <vodka-launcher>');
  process.exit(1);
}

const binary = fs.readFileSync(file);

const u16 = (offset) => binary.readUInt16LE(offset);
const u32 = (offset) => binary.readUInt32LE(offset);
const u64 = (offset) => Number(binary.readBigUInt64LE(offset));

const sectionOffset = u64(0x28);
const sectionEntrySize = u16(0x3a);
const sectionCount = u16(0x3c);
const sectionStringIndex = u16(0x3e);
const sections = [];
for (let i = 0; i < sectionCount; i++) {
  const o = sectionOffset + i * sectionEntrySize;
  sections.push({
    nameOffset: u32(o),
    type: u32(o + 4),
    address: u64(o + 16),
    offset: u64(o + 24),
    size: u64(o + 32),
  });
}
const sectionStrings = sections[sectionStringIndex];
const readCString = (offset) => {
  let end = offset;
  while (binary[end] !== 0) end++;
  return binary.subarray(offset, end).toString();
};
for (const section of sections) {
  section.name = readCString(sectionStrings.offset + section.nameOffset);
}

const programOffset = u64(0x20);
const programEntrySize = u16(0x36);
const programCount = u16(0x38);
const segments = [];
for (let i = 0; i < programCount; i++) {
  const o = programOffset + i * programEntrySize;
  segments.push({
    type: u32(o),
    offset: u64(o + 8),
    vaddr: u64(o + 16),
    filesz: u64(o + 32),
  });
}
const vaddrToOffset = (vaddr) => {
  for (const segment of segments) {
    if (segment.type === 1 && vaddr >= segment.vaddr && vaddr < segment.vaddr + segment.filesz) {
      return segment.offset + (vaddr - segment.vaddr);
    }
  }
  throw new Error(`unmapped virtual address 0x${vaddr.toString(16)}`);
};
const offsetToVaddr = (offset) => {
  for (const segment of segments) {
    if (segment.type === 1 && offset >= segment.offset && offset < segment.offset + segment.filesz) {
      return segment.vaddr + (offset - segment.offset);
    }
  }
  throw new Error(`unmapped file offset 0x${offset.toString(16)}`);
};

const rela = sections.find((section) => section.name === '.rela.dyn');
const relocationBySlot = new Map();
const slotByAddend = new Map();
for (let o = rela.offset; o < rela.offset + rela.size; o += 24) {
  const slot = u64(o);
  const addend = u64(o + 16);
  relocationBySlot.set(slot, addend);
  if (!slotByAddend.has(addend)) slotByAddend.set(addend, []);
  slotByAddend.get(addend).push(slot);
}

const patchPathString = (from, to) => {
  const fromBytes = Buffer.from(from);
  const toBytes = Buffer.from(to);
  if (fromBytes.length !== toBytes.length) {
    throw new Error(`replacement length mismatch: ${from} vs ${to}`);
  }
  let count = 0;
  let at = 0;
  while ((at = binary.indexOf(fromBytes, at)) !== -1) {
    toBytes.copy(binary, at);
    count++;
    at += fromBytes.length;
  }
  if (count !== 1) throw new Error(`expected one occurrence of ${from}, found ${count}`);
  console.log(`patched path ${from} -> ${to}`);
};

const patchCssAsset = () => {
  const assets = binary.toString('latin1').matchAll(/\/assets\/[A-Za-z0-9._-]+\.css/g);
  for (const match of assets) {
    const path = match[0];
    const offset = match.index;
    const length = Buffer.byteLength(path);
    let vaddr;
    try {
      vaddr = offsetToVaddr(offset);
    } catch {
      continue;
    }
    for (const slot of slotByAddend.get(vaddr) || []) {
      const metaOffset = vaddrToOffset(slot);
      if (u64(metaOffset + 8) !== length) continue;
      const dataVaddr = relocationBySlot.get(slot + 16);
      const dataLength = u64(metaOffset + 24);
      if (dataVaddr === undefined || !dataLength) continue;
      const dataOffset = vaddrToOffset(dataVaddr);
      const css = zlib.brotliDecompressSync(binary.subarray(dataOffset, dataOffset + dataLength)).toString();
      const oldRule = '.guided-setup.onboarding-card{max-width:none;container-type:inline-size}';
      const newRule = '.guided-setup.onboarding-card{max-width:none;width:100%;container-type:inline-size}';
      if (!css.includes(oldRule)) throw new Error(`target CSS rule not found in ${path}`);
      const patchedCss = css.replace(oldRule, newRule);
      const compressed = zlib.brotliCompressSync(Buffer.from(patchedCss), {
        params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11 },
      });
      if (compressed.length > dataLength) {
        throw new Error(`patched CSS is larger than the embedded slice (${compressed.length} > ${dataLength})`);
      }
      compressed.copy(binary, dataOffset);
      binary.writeBigUInt64LE(BigInt(compressed.length), vaddrToOffset(slot + 24));
      console.log(`patched ${path}: CSS ${css.length} -> ${patchedCss.length} chars, brotli ${dataLength} -> ${compressed.length} bytes`);
      return;
    }
  }
  throw new Error('embedded CSS asset not found');
};

patchCssAsset();
patchPathString('/usr/bin/realpath', '/etc/realpath-vdk');
patchPathString('/usr/bin/xdg-open', '/etc/xdg-open-vdk');
patchPathString('/bin/bash', '/etc/bash');
patchPathString('/usr/bin/nvidia-smi', '/etc/nvidia-smi-vdk');

fs.writeFileSync(file, binary);
