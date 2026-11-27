'use strict';

/**
 * An asynchronous bootstrap function that runs before
 * your application gets started.
 *
 * Builds the frontend automatically once Strapi is listening, because
 * the Gatsby build pulls its data from this Strapi instance. This way a
 * fresh container serves an up-to-date site without a manual trigger.
 * Enabled in production by default; override with AUTO_BUILD_FRONTEND=true/false.
 */

module.exports = () => {
  const auto = process.env.AUTO_BUILD_FRONTEND;
  const enabled =
    auto !== undefined ? auto === 'true' : process.env.NODE_ENV === 'production';
  if (!enabled) return;

  strapi.server.once('listening', () => {
    strapi.services.update.buildFrontend();
  });
};
