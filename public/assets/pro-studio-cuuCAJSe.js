/* Local stand-in for the server-gated pro tier module.

   The live build only serves pro-studio-cuuCAJSe.js to authenticated pro
   sessions; anonymous fetches get a 404. The bundle reads one export from it
   during export: `tier`, compared against the active plan. Offline the plan
   is unlocked, so the module reports the studio tier the bundle expects. */
export const tier = 'studio';
export default { tier };
