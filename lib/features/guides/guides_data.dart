import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:material_ui/material_ui.dart';

/// Offline advice, written in our own words from the public pages named in [Guide.source].
class Guide {
  const Guide({
    required this.title,
    required this.icon,
    required this.sections,
    required this.source,
    this.hazard,
    this.call = '112',
  });

  final String title;
  final IconData icon;
  final List<(String heading, List<String> steps)> sections;
  final String source;
  final Hazard? hazard;

  /// The number to call first.
  final String call;

  bool matches(String words) {
    final text = [
      title,
      for (final (h, s) in sections) ...[h, ...s],
    ].join(' ').toLowerCase();
    return words.toLowerCase().split(' ').where((w) => w.isNotEmpty).every(text.contains);
  }
}

const disasterGuides = [
  Guide(
    title: 'Flood',
    icon: Icons.flood_rounded,
    hazard: Hazard.flood,
    source: 'Ready.gov floods page',
    sections: [
      (
        'Do now',
        [
          'Move to higher ground or an upper floor. Go early, before roads are covered.',
          'Never walk, swim or drive through moving water. 15 cm can knock you over, and 30 cm can carry a vehicle away.',
          'Stay off bridges over fast water, and do not go around barricades.',
          'Switch off the mains only if you can reach it without touching water.',
        ],
      ),
      (
        'If you are trapped',
        [
          'Go to the highest floor, then the roof if water keeps rising. Do not shut yourself in an attic with no way out.',
          'In a car, stay inside until water starts to come in. Then get onto the roof and call 112.',
          'Signal with a bright cloth, torch or whistle, and turn on SOS in this app.',
        ],
      ),
      (
        'Afterwards',
        [
          'Return only when officials say it is safe.',
          'Keep away from fallen wires and wet electrical equipment.',
          'Flood water is dirty. Avoid wading in it, boil drinking water, and throw away food it has touched.',
        ],
      ),
      (
        'Get ready',
        [
          'Learn your way to higher ground on this app before the rain starts.',
          'Keep papers, medicines and chargers in a waterproof bag.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Cyclone',
    icon: Icons.cyclone_rounded,
    hazard: Hazard.cyclone,
    source: 'General public safety advice. Follow IMD and district orders first',
    sections: [
      (
        'Before it arrives',
        [
          'If you are told to leave, leave at once. Do not wait for the wind.',
          'People near the sea, in low areas or in huts and sheet-roofed houses should move first.',
          'Tie down or bring in loose sheets, pots and boards. The wind turns them into weapons.',
          'Charge phones, fill water, and keep a torch ready.',
        ],
      ),
      (
        'While it is here',
        [
          'Stay inside, in a small room away from windows.',
          'If the wind suddenly stops, stay in. It may be the calm middle, and strong wind can return from the other side.',
          'Do not go to the beach or near the sea, which can rise quickly.',
        ],
      ),
      (
        'Afterwards',
        [
          'Wait for the official all clear.',
          'Stay far from hanging wires, broken poles and damaged trees.',
          'Check buildings from outside before you go in.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Earthquake',
    icon: Icons.vibration_rounded,
    hazard: Hazard.earthquake,
    source: 'National Center for Seismology, Government of India',
    sections: [
      (
        'While it shakes',
        [
          'Indoors: get under a strong table or bed, or against an inside wall. Cover your head and hold on.',
          'Keep away from glass, windows and outside doors. Do not rush out, because crowds and falling objects hurt people.',
          'Outdoors: move away from buildings and wires, and stay in the open until it stops.',
          'In a vehicle: stop as soon as you can and stay inside.',
        ],
      ),
      (
        'When it stops',
        [
          'Expect aftershocks. Walk to open ground.',
          'Turn off the gas. Do not light a flame or use a switch if you smell gas.',
          'Open cupboards carefully, as things may fall out.',
          'Near the coast, go inland and uphill at once. A tsunami may follow.',
        ],
      ),
      (
        'Get ready',
        ['Keep heavy things and glass on low shelves.', 'Learn where to switch off water, gas and electricity.'],
      ),
    ],
  ),
  Guide(
    title: 'Tsunami',
    icon: Icons.tsunami_rounded,
    hazard: Hazard.tsunami,
    source: 'Ready.gov tsunamis page',
    sections: [
      (
        'Natural warning signs',
        [
          'A long or strong earthquake near the coast.',
          'The sea suddenly pulling back, or suddenly rising.',
          'A loud roar from the sea, like a train or aircraft.',
        ],
      ),
      (
        'Do now',
        [
          'Go at once. Do not wait for an official order or go to look at the sea.',
          'Move as far inland and as high as you can. On flat coast, aim for at least 2 to 3 km inland.',
          'Walk or cycle if roads are jammed.',
          'If you cannot get far, climb to an upper floor of a strong concrete building.',
          'If you are in the water, hold on to something that floats.',
        ],
      ),
      (
        'Afterwards',
        [
          'Stay away for hours. More waves can come, and a later one can be the biggest.',
          'Return only after the official all clear.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Landslide',
    icon: Icons.landslide_rounded,
    hazard: Hazard.landslide,
    source: 'Ready.gov landslides page',
    sections: [
      (
        'Warning signs',
        [
          'A faint rumble that gets louder, trees cracking or rocks knocking together.',
          'A stream that suddenly rises, falls or turns from clear to muddy.',
          'New cracks in the ground or walls, or doors that start to stick.',
        ],
      ),
      (
        'Do now',
        [
          'Move uphill and to the side, out of its path. Keep away from streams and valleys.',
          'Never cross a road or bridge with water or mud flowing over it.',
          'If you cannot escape, curl up tightly and protect your head.',
        ],
      ),
      (
        'Afterwards',
        [
          'Stay away from the slide. More can fall, and floods may follow.',
          'Tell rescuers where people may be trapped. Do not walk onto the slide yourself.',
          'In heavy rain on a slope, stay awake and alert. Many deaths happen while people sleep.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Fire',
    icon: Icons.local_fire_department_rounded,
    hazard: Hazard.fire,
    call: '101',
    source: 'Ready.gov home fires page',
    sections: [
      (
        'Get out',
        [
          'Leave at once and leave your things. A fire can become deadly in two minutes.',
          'Stay low, under the smoke.',
          'Touch a closed door with the back of your hand. If it is hot, use another way out.',
          'Use the stairs, never the lift. Close doors behind you.',
          'Once out, stay out. Call 101 or 112.',
        ],
      ),
      (
        'If you cannot get out',
        [
          'Close the door and block the gaps with wet cloth.',
          'Go to a window, wave something bright, and call 101 with your floor and room.',
        ],
      ),
      ('If clothes catch fire', ['Stop, drop to the ground and roll. Cover your face with your hands.']),
      (
        'Cooking gas',
        [
          'If you smell gas, do not touch any switch or flame.',
          'Open doors and windows, close the cylinder valve, and go outside. Call 1906, the LPG leak helpline.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Extreme heat',
    icon: Icons.thermostat_rounded,
    call: '108',
    source: 'NHS heatstroke page',
    sections: [
      (
        'Stay safe',
        [
          'Keep out of the sun from 11 am to 3 pm.',
          'Drink water often, even when you are not thirsty. Wear light, loose clothes.',
          'Check on babies, older people and anyone who is ill.',
          'Never leave a child or animal in a parked vehicle.',
        ],
      ),
      (
        'Heat exhaustion: dizzy, sick, sweating a lot',
        [
          'Move to a cool place, loosen clothes, and sip water or ORS.',
          'Cool the skin with a wet cloth and a fan.',
          'They should feel better within 30 minutes. If not, call 108.',
        ],
      ),
      (
        'Heatstroke: very hot, confused, fitting or passed out',
        [
          'This is an emergency. Call 108.',
          'Cool them with cold water or wet sheets while you wait. Put cold packs in the armpits and on the neck.',
          'Do not give drinks to someone who is confused or unconscious.',
        ],
      ),
    ],
  ),
];

const firstAidGuides = [
  Guide(
    title: 'Not breathing (CPR)',
    icon: Icons.favorite_rounded,
    call: '108',
    source: 'St John Ambulance, British Red Cross and American Heart Association (2025)',
    sections: [
      (
        'Do this',
        [
          'Shout and tap their shoulders. If there is no response and no normal breathing, call 108 on speaker. '
              'Gasping is not normal breathing.',
          'Lay them flat on something firm. Put both hands, one on top of the other, in the centre of the chest.',
          'Push straight down 5 to 6 cm, 100 to 120 times a minute. That is about 2 pushes a second. Let the chest rise each time.',
          'If you are trained, give 2 breaths after every 30 pushes. If not, just keep pushing.',
          'Swap with someone every 1 to 2 minutes. Do not stop until help takes over or they breathe.',
        ],
      ),
      (
        'Children',
        [
          'Over 1 year: use one hand. Push down about 5 cm.',
          'Under 1 year: put your hands around the chest and push with both thumbs, side by side in the centre. If '
              'your hands do not reach, use the heel of one hand. Push down about 4 cm.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Heavy bleeding',
    icon: Icons.bloodtype_rounded,
    call: '108',
    source: 'British Red Cross',
    sections: [
      (
        'Do this',
        [
          'Press hard on the wound with a clean cloth, or with whatever you have.',
          'Call 108.',
          'Keep pressing until help arrives. If the cloth is soaked, replace it and press again.',
          'Lay them down and keep them warm if they look pale, cold or faint.',
        ],
      ),
      (
        'Do not',
        [
          'Do not pull out anything stuck in the wound. Press around it instead.',
          'Do not wash a wound that is bleeding heavily.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Drowning',
    icon: Icons.pool_rounded,
    call: '108',
    source: 'British Red Cross',
    sections: [
      (
        'Do this',
        [
          'Do not go into the water after them. Throw something that floats, or reach with a pole or rope.',
          'Once they are out, check for breathing. If there is none, call 108.',
          'Give 5 rescue breaths. Then give 30 chest pushes and 2 breaths, and repeat.',
          'If you cannot give breaths, push on the chest without stopping.',
          'If they start breathing, keep them warm and on their side. They still need a hospital.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Snakebite',
    icon: Icons.pest_control_rounded,
    call: '108',
    source: 'World Health Organization',
    sections: [
      (
        'Do this',
        [
          'Move away from the snake. Do not try to catch or kill it.',
          'Keep the person calm and as still as possible. Take off rings, bangles and tight clothes near the bite.',
          'Support the bitten limb with a splint so it does not move.',
          'Go straight to a hospital that has antivenom. Carry the person, do not let them walk. Call 108.',
          'If they vomit, lay them on their left side.',
        ],
      ),
      (
        'Do not',
        [
          'Do not cut the bite, suck it, or tie a tight band around the limb.',
          'Do not use herbs, stones or a traditional healer. They waste the time that saves lives.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Electric shock',
    icon: Icons.bolt_rounded,
    call: '108',
    source: 'General first aid advice',
    sections: [
      (
        'Do this',
        [
          'Do not touch the person while they are touching the power.',
          'Switch off the mains. If you cannot, push the wire away with something dry that does not conduct, such as a wooden stick.',
          'Stay far from fallen power lines, and keep others away. Call the electricity board or 112.',
          'When it is safe, check for breathing. Start CPR if there is none, and call 108.',
          'Everyone who has had a strong shock needs a doctor, even if they feel fine.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Burns',
    icon: Icons.whatshot_rounded,
    call: '108',
    source: 'NHS burns page',
    sections: [
      (
        'Do this',
        [
          'Hold the burn under cool running water for 20 minutes. Start as soon as you can.',
          'Take off jewellery and clothes near the burn, but not anything stuck to it.',
          'Cover it loosely with clean plastic film or a clean cloth.',
          'Go to hospital for burns that are large, deep, on the face, or from chemicals or electricity.',
        ],
      ),
      ('Do not', ['Do not use ice, toothpaste, oil, butter or cream.', 'Do not burst blisters.']),
    ],
  ),
  Guide(
    title: 'Choking',
    icon: Icons.sick_rounded,
    call: '108',
    source: 'British Red Cross and American Heart Association (2025)',
    sections: [
      (
        'Do this',
        [
          'If they can cough, let them cough.',
          'If they cannot, bend them forward and give up to 5 firm blows between the shoulder blades.',
          'Still choking? Stand behind them, hold around the waist, and pull sharply in and up above the belly button, up to 5 times.',
          'Repeat both and call 108. If they pass out, start CPR.',
        ],
      ),
      (
        'Babies under 1 year',
        [
          'Never squeeze a baby\'s belly. Lay them face down along your arm and give up to 5 back blows, then up to 5 '
              'chest pushes with the heel of one hand.',
        ],
      ),
    ],
  ),
  Guide(
    title: 'Broken bone',
    icon: Icons.personal_injury_rounded,
    call: '108',
    source: 'British Red Cross',
    sections: [
      (
        'Do this',
        [
          'Keep the injured part still. Support it with a cushion or rolled clothes.',
          'Call 108 if they cannot move or are in a lot of pain.',
          'Stop any bleeding by pressing around the bone, not on it.',
        ],
      ),
      (
        'Do not',
        [
          'Do not try to straighten it.',
          'Do not move someone with a neck or back injury unless they are in danger where they are.',
        ],
      ),
    ],
  ),
];

/// What to keep in a bag by the door.
const kitItems = [
  'Drinking water for 3 days',
  'Dry food for 3 days',
  'Regular medicines and prescriptions',
  'First aid box and ORS',
  'Torch and spare batteries',
  'Power bank and charging cable',
  'Whistle',
  'Aadhaar, bank and land papers in a waterproof cover',
  'Some cash',
  'Clothes and a blanket',
  'Soap, mask and sanitary pads',
  'Baby, elderly or pet needs',
];
