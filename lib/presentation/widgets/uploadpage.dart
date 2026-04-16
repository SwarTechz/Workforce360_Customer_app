import 'package:flutter/material.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
class UploadPage extends StatelessWidget {
  UploadPage({super.key});



  final skillData = [
    {
      "industryType": "General / Unskilled Roles",
      "tier": "Tier 1",
      "wage" : "250/hr",
      "skillCategories": [
        {
          "name": "Helpers / Assistants",
          "subCategories": [
            {
              "name": "Factory Helper"
            },
            {
              "name": "Construction Helper"
            },
            {
              "name": "Workshop Helper"
            },
            {
              "name": "Office Helper"
            }
          ]
        },
        {
          "name": "Loaders & Unloaders",
          "subCategories": [
            {
              "name": "Truck Loader"
            },
            {
              "name": "Warehouse Loader"
            },
            {
              "name": "Port Loader"
            },
            {
              "name": "Market Loader"
            }
          ]
        },
        {
          "name": "Cleaners / Janitors",
          "subCategories": [
            {
              "name": "Office Cleaner"
            },
            {
              "name": "Industrial Cleaner"
            },
            {
              "name": "Hospital Cleaner"
            },
            {
              "name": "Mall Cleaner"
            }
          ]
        },
        {
          "name": "Housekeeping Staff",
          "subCategories": [
            {
              "name": "Hotel Room Boy"
            },
            {
              "name": "Office Housekeeping"
            },
            {
              "name": "Mall Cleaning Staff"
            }
          ]
        },
        {
          "name": "Security Guards",
          "subCategories": [
            {
              "name": "Residential Guard"
            },
            {
              "name": "Industrial Guard"
            },
            {
              "name": "Event Security"
            },
            {
              "name": "Mall Guard"
            }
          ]
        },
        {
          "name": "Office Boys / Peons",
          "subCategories": [
            {
              "name": "Document Runner"
            },
            {
              "name": "Tea Boy"
            },
            {
              "name": "Errand Boy"
            }
          ]
        },
        {
          "name": "Delivery Boys / Couriers",
          "subCategories": [
            {
              "name": "Food Delivery"
            },
            {
              "name": "E-commerce Delivery"
            },
            {
              "name": "Local Courier Runner"
            }
          ]
        },
        {
          "name": "Warehouse Staff",
          "subCategories": [
            {
              "name": "Picker"
            },
            {
              "name": "Packer"
            },
            {
              "name": "Sorter"
            },
            {
              "name": "Scanner"
            }
          ]
        },
        {
          "name": "Gardeners / Mali",
          "subCategories": [
            {
              "name": "Landscaper"
            },
            {
              "name": "Park Maintainer"
            },
            {
              "name": "Nursery Worker"
            }
          ]
        },
        {
          "name": "Attendants",
          "subCategories": [
            {
              "name": "Ward Boy (Hospital)"
            },
            {
              "name": "Office Attendant"
            },
            {
              "name": "Petrol Pump Attendant"
            }
          ]
        },
        {
          "name": "Parking/Toll Staff",
          "subCategories": [
            {
              "name": "Parking Attendant"
            },
            {
              "name": "Toll Booth Worker"
            }
          ]
        },
        {
          "name": "Domestic Helpers",
          "subCategories": [
            {
              "name": "Nanny"
            },
            {
              "name": "Cook Helper"
            },
            {
              "name": "Housemaid"
            }
          ]
        },
        {
          "name": "Construction Laborers",
          "subCategories": [
            {
              "name": "Site Helper"
            },
            {
              "name": "Brick Carrier"
            },
            {
              "name": "Mixer Helper"
            }
          ]
        },
        {
          "name": "Agricultural Workers",
          "subCategories": [
            {
              "name": "Harvester"
            },
            {
              "name": "Planter"
            },
            {
              "name": "Irrigation Helper"
            },
            {
              "name": "Weeder"
            }
          ]
        },
        {
          "name": "Material Handlers",
          "subCategories": [
            {
              "name": "Assembly Line Loader"
            },
            {
              "name": "Packing Line Assistant"
            }
          ]
        },
        {
          "name": "Porters / Coolies",
          "subCategories": [
            {
              "name": "Railway Porter"
            },
            {
              "name": "Market Porter"
            },
            {
              "name": "Transport Hub Porter"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Construction & Civil",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Masons",
          "subCategories": [
            {
              "name": "Brick Mason"
            },
            {
              "name": "Tile Mason"
            },
            {
              "name": "Marble Mason"
            },
            {
              "name": "Stone Mason"
            }
          ]
        },
        {
          "name": "Concrete Workers",
          "subCategories": [
            {
              "name": "Mixer Operator"
            },
            {
              "name": "Finisher"
            },
            {
              "name": "Vibrator Operator"
            }
          ]
        },
        {
          "name": "Plasterers",
          "subCategories": [
            {
              "name": "Wall Plasterer"
            },
            {
              "name": "Ceiling Plasterer"
            }
          ]
        },
        {
          "name": "Steel Fixers",
          "subCategories": [
            {
              "name": "Bar Bender"
            },
            {
              "name": "Rebar Fixer"
            }
          ]
        },
        {
          "name": "Scaffolders",
          "subCategories": [
            {
              "name": "Shuttering Carpenter"
            },
            {
              "name": "Formwork Carpenter"
            }
          ]
        },
        {
          "name": "Painters",
          "subCategories": [
            {
              "name": "Building Painter"
            },
            {
              "name": "Industrial Painter"
            },
            {
              "name": "Spray Painter"
            }
          ]
        },
        {
          "name": "Roof Workers",
          "subCategories": [
            {
              "name": "Roofer"
            },
            {
              "name": "Waterproofing Worker"
            }
          ]
        },
        {
          "name": "Road Workers",
          "subCategories": [
            {
              "name": "Paver"
            },
            {
              "name": "Asphalt Worker"
            },
            {
              "name": "Roller Operator"
            }
          ]
        },
        {
          "name": "Survey Assistants",
          "subCategories": [
            {
              "name": "Land Survey Helper"
            },
            {
              "name": "Measurement Assistant"
            }
          ]
        },
        {
          "name": "Demolition Workers",
          "subCategories": [
            {
              "name": "Building Demolition Helper"
            },
            {
              "name": "Blasting Assistant"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Mechanical, Metal & Fabrication",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Welders",
          "subCategories": [
            {
              "name": "Arc Welder"
            },
            {
              "name": "MIG Welder"
            },
            {
              "name": "TIG Welder"
            },
            {
              "name": "Gas Welder"
            }
          ]
        },
        {
          "name": "Fitters",
          "subCategories": [
            {
              "name": "Pipe Fitter"
            },
            {
              "name": "Mechanical Fitter"
            },
            {
              "name": "Structural Fitter"
            },
            {
              "name": "Machine Fitter"
            }
          ]
        },
        {
          "name": "Fabricators",
          "subCategories": [
            {
              "name": "Sheet Metal Fabricator"
            },
            {
              "name": "Structural Fabricator"
            }
          ]
        },
        {
          "name": "Metal Workers",
          "subCategories": [
            {
              "name": "Blacksmith"
            },
            {
              "name": "Forging Worker"
            },
            {
              "name": "Foundry Worker"
            },
            {
              "name": "Caster"
            }
          ]
        },
        {
          "name": "Machine Operators",
          "subCategories": [
            {
              "name": "CNC Operator"
            },
            {
              "name": "Lathe Operator"
            },
            {
              "name": "Milling Operator"
            },
            {
              "name": "Drill Operator"
            }
          ]
        },
        {
          "name": "Tool Makers",
          "subCategories": [
            {
              "name": "Tool & Die Maker"
            },
            {
              "name": "Mould Maker"
            }
          ]
        },
        {
          "name": "Boilermakers",
          "subCategories": [
            {
              "name": "Boiler Installer"
            },
            {
              "name": "Boiler Repair Worker"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Electrical, Electronics & Plumbing",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Electricians",
          "subCategories": [
            {
              "name": "Domestic Electrician"
            },
            {
              "name": "Industrial Electrician"
            },
            {
              "name": "High Voltage Electrician"
            }
          ]
        },
        {
          "name": "Plumbers",
          "subCategories": [
            {
              "name": "Residential Plumber"
            },
            {
              "name": "Commercial Plumber"
            },
            {
              "name": "Industrial Plumber"
            }
          ]
        },
        {
          "name": "Pipefitters",
          "subCategories": [
            {
              "name": "Steamfitter"
            },
            {
              "name": "Pipeline Installer"
            }
          ]
        },
        {
          "name": "Refrigeration & AC",
          "subCategories": [
            {
              "name": "AC Technician"
            },
            {
              "name": "Refrigeration Mechanic"
            }
          ]
        },
        {
          "name": "Lift Mechanics",
          "subCategories": [
            {
              "name": "Elevator Installer"
            },
            {
              "name": "Lift Repair Technician"
            }
          ]
        },
        {
          "name": "Solar Technicians",
          "subCategories": [
            {
              "name": "Rooftop Solar Installer"
            },
            {
              "name": "Solar Maintenance Worker"
            }
          ]
        },
        {
          "name": "Cable Installers",
          "subCategories": [
            {
              "name": "Telephone Line Worker"
            },
            {
              "name": "Internet/Fiber Technician"
            }
          ]
        },
        {
          "name": "Panel Technicians",
          "subCategories": [
            {
              "name": "Electrical Panel Operator"
            },
            {
              "name": "Switchgear Worker"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Automobile & Transport",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Drivers",
          "subCategories": [
            {
              "name": "Car Driver"
            },
            {
              "name": "Bus Driver"
            },
            {
              "name": "Truck Driver"
            },
            {
              "name": "Tractor Driver"
            },
            {
              "name": "Crane Operator"
            },
            {
              "name": "Forklift Operator"
            }
          ]
        },
        {
          "name": "Mechanics",
          "subCategories": [
            {
              "name": "Two-Wheeler Mechanic"
            },
            {
              "name": "Four-Wheeler Mechanic"
            },
            {
              "name": "Heavy Vehicle Mechanic"
            }
          ]
        },
        {
          "name": "Service Staff",
          "subCategories": [
            {
              "name": "Tyre Technician"
            },
            {
              "name": "Battery Service Worker"
            },
            {
              "name": "Auto Body Repair Technician"
            }
          ]
        },
        {
          "name": "Support Roles",
          "subCategories": [
            {
              "name": "Vehicle Washer"
            },
            {
              "name": "Garage Helper"
            },
            {
              "name": "Spare Parts Handler"
            }
          ]
        },
        {
          "name": "Fuel Station Staff",
          "subCategories": [
            {
              "name": "Pump Attendant"
            },
            {
              "name": "Air/Water Service Worker"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Textile, Garments & Leather",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Tailors",
          "subCategories": [
            {
              "name": "Domestic Tailor"
            },
            {
              "name": "Industrial Tailor"
            },
            {
              "name": "Pattern Maker"
            }
          ]
        },
        {
          "name": "Stitching Workers",
          "subCategories": [
            {
              "name": "Machine Operator"
            },
            {
              "name": "Hand Stitcher"
            }
          ]
        },
        {
          "name": "Embroiderers",
          "subCategories": [
            {
              "name": "Hand Embroiderer"
            },
            {
              "name": "Machine Embroiderer"
            },
            {
              "name": "Computerized Embroiderer"
            }
          ]
        },
        {
          "name": "Weavers",
          "subCategories": [
            {
              "name": "Loom Operator"
            },
            {
              "name": "Handloom Weaver"
            }
          ]
        },
        {
          "name": "Cutters",
          "subCategories": [
            {
              "name": "Fabric Cutter"
            },
            {
              "name": "Leather Cutter"
            }
          ]
        },
        {
          "name": "Dyers/Printers",
          "subCategories": [
            {
              "name": "Textile Dyer"
            },
            {
              "name": "Block Printer"
            },
            {
              "name": "Screen Printer"
            }
          ]
        },
        {
          "name": "Leather Workers",
          "subCategories": [
            {
              "name": "Shoe Maker"
            },
            {
              "name": "Bag Maker"
            },
            {
              "name": "Leather Craftsman"
            }
          ]
        },
        {
          "name": "Repair Staff",
          "subCategories": [
            {
              "name": "Cobbler"
            },
            {
              "name": "Shoe Repair Worker"
            }
          ]
        },
        {
          "name": "Quilters",
          "subCategories": [
            {
              "name": "Mattress Maker"
            },
            {
              "name": "Quilt Maker"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Wood, Furniture & Handicrafts",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Carpenters",
          "subCategories": [
            {
              "name": "Furniture Carpenter"
            },
            {
              "name": "Modular Carpenter"
            },
            {
              "name": "Construction Carpenter"
            }
          ]
        },
        {
          "name": "Upholsterers",
          "subCategories": [
            {
              "name": "Sofa Upholsterer"
            },
            {
              "name": "Chair Upholsterer"
            }
          ]
        },
        {
          "name": "Polishers",
          "subCategories": [
            {
              "name": "Furniture Polisher"
            },
            {
              "name": "Wood Varnisher"
            }
          ]
        },
        {
          "name": "Machine Operators",
          "subCategories": [
            {
              "name": "Wood Cutting Operator"
            },
            {
              "name": "Saw Machine Operator"
            }
          ]
        },
        {
          "name": "Handicraft Workers",
          "subCategories": [
            {
              "name": "Bamboo Worker"
            },
            {
              "name": "Cane Worker"
            },
            {
              "name": "Clay Artisan"
            },
            {
              "name": "Terracotta Maker"
            }
          ]
        },
        {
          "name": "Glass Workers",
          "subCategories": [
            {
              "name": "Glass Cutter"
            },
            {
              "name": "Glass Etcher"
            },
            {
              "name": "Glass Blower"
            }
          ]
        },
        {
          "name": "Potters",
          "subCategories": [
            {
              "name": "Clay Potter"
            },
            {
              "name": "Ceramic Worker"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Food & Hospitality",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Cooks",
          "subCategories": [
            {
              "name": "Restaurant Cook"
            },
            {
              "name": "Hotel Cook"
            },
            {
              "name": "Industrial Mess Cook"
            },
            {
              "name": "Catering Cook"
            }
          ]
        },
        {
          "name": "Bakers",
          "subCategories": [
            {
              "name": "Bread Maker"
            },
            {
              "name": "Cake Maker"
            },
            {
              "name": "Pastry Chef"
            }
          ]
        },
        {
          "name": "Meat Workers",
          "subCategories": [
            {
              "name": "Butcher"
            },
            {
              "name": "Fish Cleaner"
            },
            {
              "name": "Meat Cutter"
            }
          ]
        },
        {
          "name": "Service Staff",
          "subCategories": [
            {
              "name": "Waiter"
            },
            {
              "name": "Steward"
            },
            {
              "name": "Bartender"
            },
            {
              "name": "Barista"
            }
          ]
        },
        {
          "name": "Kitchen Helpers",
          "subCategories": [
            {
              "name": "Dishwasher"
            },
            {
              "name": "Prep Helper"
            },
            {
              "name": "Food Cutter"
            }
          ]
        },
        {
          "name": "Food Processing",
          "subCategories": [
            {
              "name": "Sorting Worker"
            },
            {
              "name": "Packing Worker"
            },
            {
              "name": "Dairy Worker"
            }
          ]
        },
        {
          "name": "Cold Storage Staff",
          "subCategories": [
            {
              "name": "Loader"
            },
            {
              "name": "Temperature Checker"
            },
            {
              "name": "Packing Line Helper"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Plastic, Chemical & Manufacturing",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Plastic Workers",
          "subCategories": [
            {
              "name": "Injection Molding Operator"
            },
            {
              "name": "Extruder Operator"
            }
          ]
        },
        {
          "name": "Rubber Workers",
          "subCategories": [
            {
              "name": "Tyre Worker"
            },
            {
              "name": "Rubber Mixing Worker"
            }
          ]
        },
        {
          "name": "Chemical Plant Staff",
          "subCategories": [
            {
              "name": "Plant Helper"
            },
            {
              "name": "Mixing Worker"
            },
            {
              "name": "Blending Worker"
            }
          ]
        },
        {
          "name": "Surface Treatment",
          "subCategories": [
            {
              "name": "Electroplating Worker"
            },
            {
              "name": "Coating Worker"
            },
            {
              "name": "Paint Shop Worker"
            }
          ]
        },
        {
          "name": "Packaging Line",
          "subCategories": [
            {
              "name": "Machine Feeder"
            },
            {
              "name": "Manual Packer"
            }
          ]
        },
        {
          "name": "Lab Helpers",
          "subCategories": [
            {
              "name": "Sample Collector"
            },
            {
              "name": "Mixing Assistant"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Printing, Paper & Packaging",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Press Operators",
          "subCategories": [
            {
              "name": "Offset Operator"
            },
            {
              "name": "Digital Printing Operator"
            },
            {
              "name": "Screen Printer"
            }
          ]
        },
        {
          "name": "Binding Staff",
          "subCategories": [
            {
              "name": "Bookbinder"
            },
            {
              "name": "Laminator"
            },
            {
              "name": "Cutting Worker"
            }
          ]
        },
        {
          "name": "Packaging Workers",
          "subCategories": [
            {
              "name": "Box Maker"
            },
            {
              "name": "Label Paster"
            },
            {
              "name": "Packing Machine Operator"
            }
          ]
        },
        {
          "name": "Paper Workers",
          "subCategories": [
            {
              "name": "Paper Mill Helper"
            },
            {
              "name": "Cutting Machine Operator"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Healthcare & Support",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Hospital Support",
          "subCategories": [
            {
              "name": "Ward Boy"
            },
            {
              "name": "Patient Attendant"
            },
            {
              "name": "Hospital Cleaner"
            }
          ]
        },
        {
          "name": "Medical Transport",
          "subCategories": [
            {
              "name": "Ambulance Driver"
            },
            {
              "name": "Stretcher Bearer"
            }
          ]
        },
        {
          "name": "Lab Support",
          "subCategories": [
            {
              "name": "Lab Helper"
            },
            {
              "name": "Sample Collector"
            }
          ]
        },
        {
          "name": "Sanitation Workers",
          "subCategories": [
            {
              "name": "Sweeper"
            },
            {
              "name": "Waste Handler"
            }
          ]
        },
        {
          "name": "Nursing Assistants",
          "subCategories": [
            {
              "name": "Patient Care Assistant"
            },
            {
              "name": "Bedside Helper"
            }
          ]
        }
      ]
    },
    {
      "industryType": "Logistics, Retail & Warehousing",
      "tier": "Tier 2",
      "skillCategories": [
        {
          "name": "Warehouse Staff",
          "subCategories": [
            {
              "name": "Picker"
            },
            {
              "name": "Sorter"
            },
            {
              "name": "Loader"
            },
            {
              "name": "Inventory Clerk"
            }
          ]
        },
        {
          "name": "Retail Helpers",
          "subCategories": [
            {
              "name": "Shelf Stacker"
            },
            {
              "name": "Cash Counter Helper"
            },
            {
              "name": "Sales Assistant"
            }
          ]
        },
        {
          "name": "Transport Staff",
          "subCategories": [
            {
              "name": "Trolley Pusher"
            },
            {
              "name": "Market Loader"
            },
            {
              "name": "Porter"
            }
          ]
        }
      ]
    }
  ];

  Future<void> uploadSkillData() async {
    final collection = FirebaseFirestore.instance.collection("skillCategories");

    for (var category in skillData) {
      String docName = (category["industryType"] as String).replaceAll('/', '_');
      await collection.doc(docName).set(category, SetOptions(merge: true));
    }


    print("✅ Data uploaded successfully!");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Upload Skills")),
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            try {
              await uploadSkillData();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("✅ Skills uploaded successfully")),
              );
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("❌ Upload failed: $e")),
              );
            }
          },
          child: const Text("Upload Skill Data"),
        ),
      ),
    );
  }
}
