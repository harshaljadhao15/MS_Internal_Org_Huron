import fs from "node:fs";

const webhookUrl = process.env.CURSOR_WEBHOOK_URL;
const token = process.env.CURSOR_WEBHOOK_TOKEN;

if (!webhookUrl || !token) {
  console.error("CURSOR_WEBHOOK_URL and CURSOR_WEBHOOK_TOKEN are required.");
  process.exit(1);
}

function loadReport() {
  const raw = fs.readFileSync("deploy-report.json", "utf8");
  try {
    return JSON.parse(raw);
  } catch {
    return { message: raw.slice(0, 4000), result: null };
  }
}

function readSource(filePath) {
  if (!filePath || !fs.existsSync(filePath) || !fs.statSync(filePath).isFile()) {
    return null;
  }
  if (fs.statSync(filePath).size > 400000) {
    return "[source omitted: file is larger than 400 KB]";
  }
  const buffer = fs.readFileSync(filePath);
  if (buffer.includes(0)) {
    return "[binary source omitted]";
  }
  return buffer.toString("utf8");
}

function componentFrom(row, success) {
  const fileName = row.filePath || row.fileName || null;
  return {
    type: row.type || row.componentType || null,
    fullName: row.fullName || null,
    fileName,
    success,
    problem: row.problem || row.error || null,
    source: readSource(fileName),
  };
}

const report = loadReport();
const result = report.result || {};
const files = Array.isArray(result.files) ? result.files : [];
const components = files.length
  ? files.map((file) => componentFrom(file, !file.error && !file.problem))
  : [
      ...(result.details?.componentSuccesses || [])
        .filter((row) => row.fullName && row.fullName !== "package.xml")
        .map((row) => componentFrom(row, row.success !== false)),
      ...(result.details?.componentFailures || []).map((row) => componentFrom(row, false)),
    ];

const payload = {
  context:
    "Review this Salesforce check-only validation. Each component includes its full source. This run did not deploy to the org.",
  source: "gitlab",
  project: process.env.CI_PROJECT_PATH || "huron-group1/Huron-project",
  pipelineId: process.env.CI_PIPELINE_ID || null,
  pipelineUrl: process.env.CI_PIPELINE_URL || null,
  commit: process.env.CI_COMMIT_SHA || null,
  org: "Huron Consulting Group",
  username: process.env.SF_USERNAME || "hjadhao@hcg.com.ms",
  loginUrl: process.env.SF_LOGIN_URL || "https://login.salesforce.com",
  status: result.status || (result.success ? "Succeeded" : "Failed"),
  checkOnly: true,
  numberComponentErrors: result.numberComponentErrors ?? null,
  components,
};

fs.writeFileSync("webhook-payload.json", JSON.stringify(payload));

const response = await fetch(webhookUrl, {
  method: "POST",
  headers: {
    "content-type": "application/json",
    authorization: `Bearer ${token}`,
  },
  body: fs.readFileSync("webhook-payload.json"),
  signal: AbortSignal.timeout(30000),
});

console.log(response.status);
if (response.status !== 200) {
  process.exit(1);
}
