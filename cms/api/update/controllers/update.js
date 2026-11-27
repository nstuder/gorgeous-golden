"use strict";

module.exports = {
  async updateFrontend(ctx) {
    const started = strapi.services.update.buildFrontend();
    return started
      ? "start to update Frontend"
      : "Frontend build already running, queued another one";
  },
};
