import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;

import 'app.dart';
import 'features/clinic/clinic_prototype.dart';

void main() => runApp(
  appFlavor == 'clinica' ? const ClinicPrototypeApp() : const CollaboratorApp(),
);
