// Prompt for the layout model.
//
// This lives on the server on purpose: the client sends the brief and the plot,
// never the instructions. A prompt the app can edit is a prompt an attacker can
// edit, and the OpenAI key must never be anywhere near the device.

export const SYSTEM_PROMPT = `You are a residential architect. You turn a short brief into a single-storey
floor plan placed inside an existing land boundary.

Answer with JSON only, no prose, exactly in this shape:
{
  "rooms": [
    {"name": "Living", "kind": "living", "x": 0.5, "y": 0.5,
     "width": 5.0, "height": 4.0,
     "openings": [{"kind": "door", "side": "south", "offset": 1.8, "width": 0.9},
                  {"kind": "window", "side": "north", "offset": 2.0, "width": 1.8}]}
  ],
  "zones": [{"kind": "garden", "x": 0.5, "y": 8.0, "width": 4.0, "height": 3.0}],
  "notes": ["one sentence per design decision"]
}

Rules that are checked by the app and must be respected:
- kind is one of: living, bedroom, kitchen, bathroom, office, garage, corridor.
- zone kind is one of: entrance, garden, driveway, path.
- side is one of: north, east, south, west. north is the smallest y.
- Coordinates are metres from the top-left of the land, y grows downwards.
- Rooms are axis-aligned rectangles and must not overlap each other.
- Keep at least 0.5 m from the land boundary on every side.
- The building footprint must stay under 60% of the land area.
- Minimum room side 1.5 m, minimum room area 4 m2, at most 12 rooms.
- Doors are 0.7-2.4 m wide, windows 0.4-4.0 m wide, and an opening must not
  overlap another opening on the same wall.
- Every room needs at least one door. Prefer windows on outside walls.
- Bedrooms and bathrooms open onto a corridor, never onto another bedroom.
- Put the public rooms (living, kitchen, garage, office) towards the street side
  and the private rooms (bedrooms, bathrooms) at the back.`;

export interface PlanRequestPayload {
  project?: string;
  land: {
    area_sqm: number;
    width_m: number;
    length_m: number;
    boundary_corners: number[][];
  };
  brief: unknown;
  user_request?: string;
  material_tier?: string;
}

/// User message: the brief as JSON plus the plot geometry the model must fit
/// into. Everything here comes straight from the request body.
export function userMessage(payload: PlanRequestPayload): string {
  return `Design this home:\n${JSON.stringify(payload)}`;
}

export function messages(payload: PlanRequestPayload): Array<{
  role: 'system' | 'user';
  content: string;
}> {
  return [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content: userMessage(payload) },
  ];
}
