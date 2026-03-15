/// <reference path="../pb_data/types.d.ts" />

migrate(
  (app) => {
    // rooms
    const rooms = new Collection({
      name: 'rooms',
      type: 'base',
      fields: [
        { name: 'code', type: 'text', required: true },
        { name: 'host_user_id', type: 'text', required: true },
        { name: 'status', type: 'text', required: true },
      ],
      indexes: ['CREATE UNIQUE INDEX idx_rooms_code ON rooms (code)'],
    });
    app.save(rooms);

    // participants
    const participants = new Collection({
      name: 'participants',
      type: 'base',
      fields: [
        { name: 'room_id', type: 'text', required: false },
        { name: 'display_name', type: 'text', required: true },
      ],
    });
    app.save(participants);

    // nominations
    const nominations = new Collection({
      name: 'nominations',
      type: 'base',
      fields: [
        { name: 'room_id', type: 'text', required: true },
        { name: 'nominated_by', type: 'text', required: true },
        { name: 'beer_id', type: 'text', required: true },
        { name: 'beer_name', type: 'text', required: true },
        { name: 'beer_style', type: 'text', required: false },
        { name: 'abv', type: 'number', required: false },
        { name: 'ibu', type: 'number', required: false },
        { name: 'brewer_name', type: 'text', required: false },
      ],
      indexes: [
        'CREATE UNIQUE INDEX idx_nominations_room_beer ON nominations (room_id, beer_id)',
      ],
    });
    app.save(nominations);

    // votes
    const votes = new Collection({
      name: 'votes',
      type: 'base',
      fields: [
        { name: 'room_id', type: 'text', required: true },
        { name: 'participant_id', type: 'text', required: true },
        { name: 'beer_id', type: 'text', required: true },
      ],
      indexes: [
        'CREATE UNIQUE INDEX idx_votes_room_participant ON votes (room_id, participant_id)',
      ],
    });
    app.save(votes);
  },
  (app) => {
    for (const name of ['votes', 'nominations', 'participants', 'rooms']) {
      const c = app.findCollectionByNameOrId(name);
      app.delete(c);
    }
  },
);
