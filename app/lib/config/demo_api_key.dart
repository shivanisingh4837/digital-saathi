// X-API-Key the app sends to the hosted Digital Saathi API (Cloud Run).
// Committed ON PURPOSE so the app runs on any machine (judges' laptops) with no setup.
// It is a hackathon demo key: the server's rate limit and Cloud Run instance cap bound what
// misuse can cost. Rotate after judging: deploy with "new,old", update this file, then "new".
// Override at build time with --dart-define=API_KEY=...
const demoApiKey = '0mJ4Njh-IetpZtdqqORWOS0mJBI8K0xb5ReWTKFVy7s';
