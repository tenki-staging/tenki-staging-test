const seconds = Number(process.env.INPUT_SECONDS || 0);
console.log(`CLO6064|hold_start=${new Date().toISOString()}|seconds=${seconds}`);
setTimeout(() => console.log(`CLO6064|hold_end=${new Date().toISOString()}`), seconds * 1000);
