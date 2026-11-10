export function ownedStorageEntries(entries, parentPrefix) {
  const files = [];
  const folders = [];
  for (const entry of entries) {
    if (
      entry === null || typeof entry !== 'object' ||
      typeof entry.name !== 'string' || !entry.name ||
      entry.name === '.' || entry.name === '..' || entry.name.includes('/')
    ) {
      continue;
    }
    const path = `${parentPrefix}/${entry.name}`;
    if (entry.id === null || entry.id === undefined) {
      folders.push(path);
    } else {
      files.push(path);
    }
  }
  return { files, folders };
}

export function batches(values, size = 1000) {
  if (!Number.isInteger(size) || size < 1) {
    throw new RangeError('size must be a positive integer');
  }
  const result = [];
  for (let start = 0; start < values.length; start += size) {
    result.push(values.slice(start, start + size));
  }
  return result;
}
