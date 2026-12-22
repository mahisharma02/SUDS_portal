// Retired: deploy only as emergency containment for an existing debug endpoint.
Deno.serve(() => new Response('Not found', { status: 404 }))
