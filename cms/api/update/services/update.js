"use strict";
const { exec } = require("child_process");
const path = require("path");

const FRONTEND_DIR = path.resolve(__dirname, "../../../../frontend");

let running = false;
let queued = false;

/**
 * Builds the Gatsby frontend. Concurrent calls are collapsed:
 * while a build is running, at most one follow-up build is queued.
 */
function buildFrontend() {
  if (running) {
    queued = true;
    return false;
  }
  running = true;
  strapi.log.info("Starting frontend build");

  exec(
    `npm run --prefix "${FRONTEND_DIR}" build`,
    { maxBuffer: 50 * 1024 * 1024 },
    (err, stdout, stderr) => {
      if (err) {
        strapi.log.error(`Frontend build failed:\n${stdout}\n${stderr}`);
      } else {
        strapi.log.info("Successfully updated Frontend");
      }
      running = false;
      if (queued) {
        queued = false;
        buildFrontend();
      }
    }
  );
  return true;
}

module.exports = { buildFrontend };
