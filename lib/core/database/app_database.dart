import 'package:disaster_evacuation_app/features/places/shelter.dart';
import 'package:path/path.dart' as path_helper;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('evacuation.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final pathString = path_helper.join(dbPath, filePath);

    return await openDatabase(
      pathString,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE shelters (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        name_translations TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        capacity INTEGER NOT NULL,
        current_occupancy INTEGER NOT NULL,
        facilities TEXT NOT NULL,
        contact TEXT NOT NULL,
        is_active INTEGER NOT NULL
      )
    ''');

    await _insertSampleData(db);
  }

  Future _insertSampleData(Database db) async {
    final shelters = [
      // Tamil Nadu - Coimbatore District
      Shelter(
        id: '1',
        name: 'Government Higher Secondary School, Pollachi',
        nameTranslations: {
          'en': 'Government Higher Secondary School, Pollachi',
          'ta': 'அரசு மேல்நிலைப் பள்ளி, பொள்ளாச்சி',
          'hi': 'सरकारी उच्चतर माध्यमिक विद्यालय, पोल्लाची',
        },
        latitude: 10.6593,
        longitude: 76.9990,
        capacity: 500,
        currentOccupancy: 120,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'First Aid'],
        contact: '+91 4259 222244',
      ),
      Shelter(
        id: '2',
        name: 'Community Hall, Anna Nagar, Pollachi',
        nameTranslations: {
          'en': 'Community Hall, Anna Nagar',
          'ta': 'சமூக மண்டபம், அண்ணா நகர்',
          'hi': 'सामुदायिक भवन, अन्ना नगर',
        },
        latitude: 10.6610,
        longitude: 77.0020,
        capacity: 300,
        currentOccupancy: 80,
        facilities: ['Water', 'Food', 'Toilets', 'Electricity'],
        contact: '+91 4259 223344',
      ),
      Shelter(
        id: '3',
        name: 'Town Hall, Pollachi Central',
        nameTranslations: {
          'en': 'Town Hall, Pollachi Central',
          'ta': 'நகர மண்டபம், பொள்ளாச்சி மையம்',
          'hi': 'टाउन हॉल, पोल्लाची केंद्रीय',
        },
        latitude: 10.6570,
        longitude: 76.9950,
        capacity: 800,
        currentOccupancy: 250,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security'],
        contact: '+91 4259 221100',
      ),
      Shelter(
        id: '4',
        name: 'District Sports Complex, Coimbatore',
        nameTranslations: {
          'en': 'District Sports Complex',
          'ta': 'மாவட்ட விளையாட்டு வளாகம்',
          'hi': 'जिला खेल परिसर',
        },
        latitude: 11.0168,
        longitude: 76.9558,
        capacity: 1000,
        currentOccupancy: 400,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security', 'Generator'],
        contact: '+91 422 2221100',
      ),
      Shelter(
        id: '5',
        name: 'Arulmigu Masani Amman Temple Hall, Pollachi',
        nameTranslations: {
          'en': 'Temple Community Center',
          'ta': 'கோயில் சமூக மையம்',
          'hi': 'मंदिर समुदाय केंद्र',
        },
        latitude: 10.6550,
        longitude: 76.9980,
        capacity: 200,
        currentOccupancy: 50,
        facilities: ['Water', 'Food', 'Toilets'],
        contact: '+91 4259 224455',
      ),
      // Chennai Region
      Shelter(
        id: '6',
        name: 'Marina Beach Relief Center, Chennai',
        nameTranslations: {
          'en': 'Marina Beach Relief Center',
          'ta': 'மெரினா கடற்கரை நிவாரண மையம்',
          'hi': 'मरीना बीच राहत केंद्र',
        },
        latitude: 13.0475,
        longitude: 80.2824,
        capacity: 1500,
        currentOccupancy: 600,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security', 'Ambulance'],
        contact: '+91 44 28446644',
      ),
      // Madurai Region
      Shelter(
        id: '7',
        name: 'Meenakshi Amman Temple Complex, Madurai',
        nameTranslations: {
          'en': 'Temple Relief Center, Madurai',
          'ta': 'கோயில் நிவாரண மையம், மதுரை',
          'hi': 'मंदिर राहत केंद्र, मदुरै',
        },
        latitude: 9.9195,
        longitude: 78.1193,
        capacity: 2000,
        currentOccupancy: 800,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security'],
        contact: '+91 452 2345678',
      ),
      // Kerala - Kochi
      Shelter(
        id: '8',
        name: 'Government School, Fort Kochi',
        nameTranslations: {
          'en': 'Government School, Fort Kochi',
          'ta': 'அரசுப் பள்ளி, கொச்சி',
          'hi': 'सरकारी स्कूल, कोच्चि',
        },
        latitude: 9.9674,
        longitude: 76.2426,
        capacity: 600,
        currentOccupancy: 200,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'First Aid'],
        contact: '+91 484 2217788',
      ),
      // Karnataka - Bangalore
      Shelter(
        id: '9',
        name: 'Cubbon Park Emergency Shelter, Bangalore',
        nameTranslations: {
          'en': 'Cubbon Park Emergency Shelter',
          'ta': 'கப்பன் பூங்கா அவசர தங்குமிடம்',
          'hi': 'क्यूबन पार्क आपातकालीन आश्रय',
        },
        latitude: 12.9762,
        longitude: 77.5929,
        capacity: 1200,
        currentOccupancy: 500,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security', 'Generator'],
        contact: '+91 80 22867112',
      ),
      // Andhra Pradesh - Visakhapatnam
      Shelter(
        id: '10',
        name: 'RK Beach Community Center, Vizag',
        nameTranslations: {
          'en': 'RK Beach Community Center',
          'ta': 'ஆர்கே கடற்கரை சமூக மையம்',
          'hi': 'आरके बीच सामुदायिक केंद्र',
        },
        latitude: 17.7231,
        longitude: 83.3260,
        capacity: 800,
        currentOccupancy: 300,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets'],
        contact: '+91 891 2566644',
      ),
    ];

    for (var shelter in shelters) {
      await db.insert('shelters', shelter.toMap());
    }
  }

  Future<List<Shelter>> getAllShelters() async {
    final db = await database;
    final result = await db.query('shelters', where: 'is_active = ?', whereArgs: [1]);
    return result.map((map) => Shelter.fromMap(map)).toList();
  }

  Future<void> insertShelter(Shelter shelter) async {
    final db = await database;
    await db.insert('shelters', shelter.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
