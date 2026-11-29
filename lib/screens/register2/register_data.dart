// lib/screens/register2/register_data.dart
// GENERATED from react-web src/lib/register-constants.ts, register-options.ts
// and register-activity.ts (design/homepage-redesign) — the registration
// wizard's option lists and per-type field sets, in React's order and
// wording. Regenerate rather than edit by hand, so the two cannot drift.

// ignore_for_file: lines_longer_than_80_chars

class RegOption {
  final String value;
  final String fr;
  final String en;
  const RegOption(this.value, this.fr, this.en);
  String label(bool english) => english ? en : fr;
}

class RegText {
  final String fr;
  final String en;
  const RegText(this.fr, this.en);
  String of(bool english) => english ? en : fr;
}

/// A field of the « Votre organisation » step (react-web EntityField).
class RegField {
  final String key;
  final RegText label;
  final RegText? hint;
  final RegText? placeholder;
  final bool required;
  /// text | tel | number | year | date | select | radio | branch
  final String kind;
  final List<RegOption> options;
  final bool dropdown;
  final String? dependsOn;
  final String? dependsValue;
  const RegField({
    required this.key,
    required this.label,
    this.hint,
    this.placeholder,
    required this.required,
    required this.kind,
    this.options = const [],
    this.dropdown = false,
    this.dependsOn,
    this.dependsValue,
  });
}

class RegEntityConfig {
  final String type;
  final RegText title;
  final RegText identification;
  final List<RegField> fields;
  const RegEntityConfig(this.type, this.title, this.identification, this.fields);
}

const kAdministrationFunctionOptions = <RegOption>[
  RegOption('Ministre / Secrétaire d\'État', 'Ministre / Secrétaire d\'État', 'Minister / Secretary of State'),
  RegOption('Secrétaire Général', 'Secrétaire Général', 'Secretary General'),
  RegOption('Directeur', 'Directeur', 'Director'),
  RegOption('Sous-Directeur', 'Sous-Directeur', 'Sub-Director'),
  RegOption('Chef de Division', 'Chef de Division', 'Head of Division'),
  RegOption('Chef de Service', 'Chef de Service', 'Chief of Service'),
  RegOption('Délégué Régional', 'Délégué Régional', 'Regional Delegate'),
  RegOption('Délégué Départemental', 'Délégué Départemental', 'Divisional Delegate'),
  RegOption('Point Focal', 'Point Focal', 'Focal Point'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kAllRespondentFunctionOptions = <RegOption>[
  RegOption('Directeur Général', 'Directeur Général', 'General Manager'),
  RegOption('Directeur des Ressources Humaines', 'Directeur des Ressources Humaines', 'Human Resources Director'),
  RegOption('Directeur Administratif et Financier', 'Directeur Administratif et Financier', 'Administrative and Financial Director'),
  RegOption('Gérant', 'Gérant', 'Manager'),
  RegOption('Chef du Personnel', 'Chef du Personnel', 'Head of Personnel'),
  RegOption('Responsable RH', 'Responsable RH', 'HR Manager'),
  RegOption('Secrétaire Général', 'Secrétaire Général', 'Secretary General'),
  RegOption('Président du Conseil d\'Administration', 'Président du Conseil d\'Administration', 'Chairman of the Board'),
  RegOption('Autre', 'Autre', 'Other'),
  RegOption('Président du Comité de Gestion', 'Président du Comité de Gestion', 'Chair of the Management Committee'),
  RegOption('Trésorier', 'Trésorier', 'Treasurer'),
  RegOption('Directeur', 'Directeur', 'Director'),
  RegOption('Gérant de coopérative', 'Gérant de coopérative', 'Cooperative Manager'),
  RegOption('Responsable d\'exploitation', 'Responsable d\'exploitation', 'Operations Manager'),
  RegOption('Ministre / Secrétaire d\'État', 'Ministre / Secrétaire d\'État', 'Minister / Secretary of State'),
  RegOption('Sous-Directeur', 'Sous-Directeur', 'Sub-Director'),
  RegOption('Chef de Division', 'Chef de Division', 'Head of Division'),
  RegOption('Chef de Service', 'Chef de Service', 'Chief of Service'),
  RegOption('Délégué Régional', 'Délégué Régional', 'Regional Delegate'),
  RegOption('Délégué Départemental', 'Délégué Départemental', 'Divisional Delegate'),
  RegOption('Point Focal', 'Point Focal', 'Focal Point'),
  RegOption('Maire', 'Maire', 'Mayor'),
  RegOption('Adjoint au Maire', 'Adjoint au Maire', 'Deputy Mayor'),
  RegOption('Président du Conseil Régional', 'Président du Conseil Régional', 'President of the Regional Council'),
  RegOption('Vice-Président du Conseil Régional', 'Vice-Président du Conseil Régional', 'Vice President of the Regional Council'),
  RegOption('Secrétaire Général de Mairie', 'Secrétaire Général de Mairie', 'Secretary General of the Council'),
  RegOption('Receveur Municipal', 'Receveur Municipal', 'Municipal Treasurer'),
  RegOption('Responsable des Ressources Humaines', 'Responsable des Ressources Humaines', 'Human Resources Officer'),
  RegOption('Coordonnateur National', 'Coordonnateur National', 'National Coordinator'),
  RegOption('Directeur Exécutif', 'Directeur Exécutif', 'Executive Director'),
  RegOption('Président', 'Président', 'President'),
  RegOption('Responsable des Programmes', 'Responsable des Programmes', 'Programme Manager'),
  RegOption('Responsable Administratif et Financier', 'Responsable Administratif et Financier', 'Administrative and Financial Officer'),
  RegOption('Chef de Projet', 'Chef de Projet', 'Project Manager'),
  RegOption('Coordonnateur de Projet', 'Coordonnateur de Projet', 'Project Coordinator'),
  RegOption('Coordonnateur Adjoint', 'Coordonnateur Adjoint', 'Deputy Coordinator'),
  RegOption('Responsable Suivi-Évaluation', 'Responsable Suivi-Évaluation', 'Monitoring and Evaluation Officer'),
  RegOption('Expert / Responsable Technique', 'Expert / Responsable Technique', 'Expert / Technical Officer'),
  RegOption('Chef d\'Antenne Régionale', 'Chef d\'Antenne Régionale', 'Head of Regional Office'),
  RegOption('Promoteur / Fondateur', 'Promoteur / Fondateur', 'Promoter / Founder'),
  RegOption('Directeur du Centre', 'Directeur du Centre', 'Centre Director'),
  RegOption('Directeur des Études', 'Directeur des Études', 'Director of Studies'),
  RegOption('Responsable Pédagogique', 'Responsable Pédagogique', 'Head of Teaching'),
  RegOption('Surveillant Général', 'Surveillant Général', 'Discipline Master'),
];

const kAreaOptions = <RegOption>[
  RegOption('Urbain', 'Urbain', 'Urban'),
  RegOption('Rural', 'Rural', 'Rural'),
];

const kAuthorizationStatusOptions = <RegOption>[
  RegOption('Oui/ Yes', 'Oui', 'Yes'),
  RegOption('Non/ No', 'Non', 'No'),
];

const kCfpTypeOptions = <RegOption>[
  RegOption('SAR/SM (RA/HECs)', 'SAR/SM', 'RA/HECs'),
  RegOption('Centre de Formation Professionnelle Rapide (CFPR)', 'Centre de Formation Professionnelle Rapide (CFPR)', 'Intensive Vocational Training Centre (IVTC)'),
  RegOption('Centre de Formation Professionnelle Privé (CFPP)', 'Centre de Formation Professionnelle Privé (CFPP)', 'Private Vocational Training Centre (PVTC)'),
  RegOption('Centre de Formation aux Métiers (CFM)', 'Centre de Formation aux Métiers (CFM)', 'Trades Training Centre (TTC)'),
  RegOption('Centre de Formation Professionnelle d\'Excellence (CFPE)', 'Centre de Formation Professionnelle d\'Excellence (CFPE)', 'Advanced Vocational Training Centre (AVTC)'),
  RegOption('Centre de Formation Professionnelle Sectorielles (CFPS)', 'Centre de Formation Professionnelle Sectorielles (CFPS)', 'Sectoral Vocational Training Centre (SVTC)'),
  RegOption('Centre National de Formation des Formateurs et de Développement des Programmes (CNFFDP)', 'Centre National de Formation des Formateurs et de Développement des Programmes (CNFFDP)', 'National Institute of Vocational Trainers and Programme Development (NIVTPD)'),
];

const kCooperativeFunctionOptions = <RegOption>[
  RegOption('Président du Conseil d\'Administration', 'Président du Conseil d\'Administration', 'Chairman of the Board'),
  RegOption('Président du Comité de Gestion', 'Président du Comité de Gestion', 'Chair of the Management Committee'),
  RegOption('Secrétaire Général', 'Secrétaire Général', 'Secretary General'),
  RegOption('Trésorier', 'Trésorier', 'Treasurer'),
  RegOption('Directeur', 'Directeur', 'Director'),
  RegOption('Gérant de coopérative', 'Gérant de coopérative', 'Cooperative Manager'),
  RegOption('Responsable d\'exploitation', 'Responsable d\'exploitation', 'Operations Manager'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kCooperativeTypeOptions = <RegOption>[
  RegOption('Coopérative simplifiée', 'Coopérative simplifiée', 'Simplified cooperative'),
  RegOption('Coopérative avec conseil d\'administration', 'Coopérative avec conseil d\'administration', 'Cooperative with board of directors'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kCtdFunctionOptions = <RegOption>[
  RegOption('Maire', 'Maire', 'Mayor'),
  RegOption('Adjoint au Maire', 'Adjoint au Maire', 'Deputy Mayor'),
  RegOption('Président du Conseil Régional', 'Président du Conseil Régional', 'President of the Regional Council'),
  RegOption('Vice-Président du Conseil Régional', 'Vice-Président du Conseil Régional', 'Vice President of the Regional Council'),
  RegOption('Secrétaire Général de Mairie', 'Secrétaire Général de Mairie', 'Secretary General of the Council'),
  RegOption('Receveur Municipal', 'Receveur Municipal', 'Municipal Treasurer'),
  RegOption('Chef de Service', 'Chef de Service', 'Chief of Service'),
  RegOption('Responsable des Ressources Humaines', 'Responsable des Ressources Humaines', 'Human Resources Officer'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kCtdTypeOptions = <RegOption>[
  RegOption('Région', 'Région', 'Region'),
  RegOption('Commune', 'Commune', 'Municipality'),
];

const kEducationSystemOptions = <RegOption>[
  RegOption('Public', 'Public', 'Public'),
  RegOption('Privé laïc', 'Privé laïc', 'Lay private'),
  RegOption('Privé confessionnel', 'Privé confessionnel', 'Private denominational'),
];

const kEnterpriseFunctionOptions = <RegOption>[
  RegOption('Directeur Général', 'Directeur Général', 'General Manager'),
  RegOption('Directeur des Ressources Humaines', 'Directeur des Ressources Humaines', 'Human Resources Director'),
  RegOption('Directeur Administratif et Financier', 'Directeur Administratif et Financier', 'Administrative and Financial Director'),
  RegOption('Gérant', 'Gérant', 'Manager'),
  RegOption('Chef du Personnel', 'Chef du Personnel', 'Head of Personnel'),
  RegOption('Responsable RH', 'Responsable RH', 'HR Manager'),
  RegOption('Secrétaire Général', 'Secrétaire Général', 'Secretary General'),
  RegOption('Président du Conseil d\'Administration', 'Président du Conseil d\'Administration', 'Chairman of the Board'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kFunctionalStatusOptions = <RegOption>[
  RegOption('Fonctionnelle', 'Fonctionnelle', 'Functional'),
  RegOption('Non-fonctionnelle', 'Non-fonctionnelle', 'Non-functional'),
  RegOption('Fermée', 'Fermée', 'Closed'),
];

const kLegalStatusOptions = <RegOption>[
  RegOption('Société unipersonnelle', 'Société unipersonnelle', 'Sole proprietorship'),
  RegOption('SARL', 'SARL', 'SARL'),
  RegOption('SA', 'SA', 'SA'),
  RegOption('SNC', 'SNC', 'SNC'),
  RegOption('Autres', 'Autres', 'Other'),
];

const kNonFunctionalReasonOptions = <RegOption>[
  RegOption('Manque d\'apprenants', 'Manque d\'apprenants', 'Lack of trainees'),
  RegOption('Manque de formateur', 'Manque de formateur', 'Lack of trainers'),
  RegOption('Raison d\'insécurité', 'Raison d\'insécurité', 'Insecurity'),
  RegOption('Agrément non valide', 'Agrément non valide', 'Invalid accreditation'),
  RegOption('Autres', 'Autres', 'Other'),
];

const kOngFunctionOptions = <RegOption>[
  RegOption('Coordonnateur National', 'Coordonnateur National', 'National Coordinator'),
  RegOption('Directeur Exécutif', 'Directeur Exécutif', 'Executive Director'),
  RegOption('Président', 'Président', 'President'),
  RegOption('Secrétaire Général', 'Secrétaire Général', 'Secretary General'),
  RegOption('Responsable des Programmes', 'Responsable des Programmes', 'Programme Manager'),
  RegOption('Responsable Administratif et Financier', 'Responsable Administratif et Financier', 'Administrative and Financial Officer'),
  RegOption('Chef de Projet', 'Chef de Projet', 'Project Manager'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kProjectNatureOptions = <RegOption>[
  RegOption('Projet/ Project', 'Projet', 'Project'),
  RegOption('Programme/ Program', 'Programme', 'Programme'),
  RegOption('Structure sous-tutelle/ Structure under supervision', 'Structure sous-tutelle', 'Structure under supervision'),
  RegOption('Autres/ Other', 'Autre', 'Other'),
];

const kProjectProgramFunctionOptions = <RegOption>[
  RegOption('Coordonnateur de Projet', 'Coordonnateur de Projet', 'Project Coordinator'),
  RegOption('Coordonnateur Adjoint', 'Coordonnateur Adjoint', 'Deputy Coordinator'),
  RegOption('Responsable Administratif et Financier', 'Responsable Administratif et Financier', 'Administrative and Financial Officer'),
  RegOption('Responsable Suivi-Évaluation', 'Responsable Suivi-Évaluation', 'Monitoring and Evaluation Officer'),
  RegOption('Expert / Responsable Technique', 'Expert / Responsable Technique', 'Expert / Technical Officer'),
  RegOption('Chef d\'Antenne Régionale', 'Chef d\'Antenne Régionale', 'Head of Regional Office'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kRespondentFunctionOptions = <RegOption>[
  RegOption('Directeur Général', 'Directeur Général', 'General Manager'),
  RegOption('Directeur des Ressources Humaines', 'Directeur des Ressources Humaines', 'Human Resources Director'),
  RegOption('Directeur Administratif et Financier', 'Directeur Administratif et Financier', 'Administrative and Financial Director'),
  RegOption('Gérant', 'Gérant', 'Manager'),
  RegOption('Chef du Personnel', 'Chef du Personnel', 'Head of Personnel'),
  RegOption('Responsable RH', 'Responsable RH', 'HR Manager'),
  RegOption('Secrétaire Général', 'Secrétaire Général', 'Secretary General'),
  RegOption('Président du Conseil d\'Administration', 'Président du Conseil d\'Administration', 'Chairman of the Board'),
  RegOption('Autre', 'Autre', 'Other'),
  RegOption('Président du Comité de Gestion', 'Président du Comité de Gestion', 'Chair of the Management Committee'),
  RegOption('Trésorier', 'Trésorier', 'Treasurer'),
  RegOption('Directeur', 'Directeur', 'Director'),
  RegOption('Gérant de coopérative', 'Gérant de coopérative', 'Cooperative Manager'),
  RegOption('Responsable d\'exploitation', 'Responsable d\'exploitation', 'Operations Manager'),
  RegOption('Ministre / Secrétaire d\'État', 'Ministre / Secrétaire d\'État', 'Minister / Secretary of State'),
  RegOption('Sous-Directeur', 'Sous-Directeur', 'Sub-Director'),
  RegOption('Chef de Division', 'Chef de Division', 'Head of Division'),
  RegOption('Chef de Service', 'Chef de Service', 'Chief of Service'),
  RegOption('Délégué Régional', 'Délégué Régional', 'Regional Delegate'),
  RegOption('Délégué Départemental', 'Délégué Départemental', 'Divisional Delegate'),
  RegOption('Point Focal', 'Point Focal', 'Focal Point'),
  RegOption('Maire', 'Maire', 'Mayor'),
  RegOption('Adjoint au Maire', 'Adjoint au Maire', 'Deputy Mayor'),
  RegOption('Président du Conseil Régional', 'Président du Conseil Régional', 'President of the Regional Council'),
  RegOption('Vice-Président du Conseil Régional', 'Vice-Président du Conseil Régional', 'Vice President of the Regional Council'),
  RegOption('Secrétaire Général de Mairie', 'Secrétaire Général de Mairie', 'Secretary General of the Council'),
  RegOption('Receveur Municipal', 'Receveur Municipal', 'Municipal Treasurer'),
  RegOption('Responsable des Ressources Humaines', 'Responsable des Ressources Humaines', 'Human Resources Officer'),
  RegOption('Coordonnateur National', 'Coordonnateur National', 'National Coordinator'),
  RegOption('Directeur Exécutif', 'Directeur Exécutif', 'Executive Director'),
  RegOption('Président', 'Président', 'President'),
  RegOption('Responsable des Programmes', 'Responsable des Programmes', 'Programme Manager'),
  RegOption('Responsable Administratif et Financier', 'Responsable Administratif et Financier', 'Administrative and Financial Officer'),
  RegOption('Chef de Projet', 'Chef de Projet', 'Project Manager'),
  RegOption('Coordonnateur de Projet', 'Coordonnateur de Projet', 'Project Coordinator'),
  RegOption('Coordonnateur Adjoint', 'Coordonnateur Adjoint', 'Deputy Coordinator'),
  RegOption('Responsable Suivi-Évaluation', 'Responsable Suivi-Évaluation', 'Monitoring and Evaluation Officer'),
  RegOption('Expert / Responsable Technique', 'Expert / Responsable Technique', 'Expert / Technical Officer'),
  RegOption('Chef d\'Antenne Régionale', 'Chef d\'Antenne Régionale', 'Head of Regional Office'),
  RegOption('Promoteur / Fondateur', 'Promoteur / Fondateur', 'Promoter / Founder'),
  RegOption('Directeur du Centre', 'Directeur du Centre', 'Centre Director'),
  RegOption('Directeur des Études', 'Directeur des Études', 'Director of Studies'),
  RegOption('Responsable Pédagogique', 'Responsable Pédagogique', 'Head of Teaching'),
  RegOption('Surveillant Général', 'Surveillant Général', 'Discipline Master'),
];

const kRespondentFunctionOther = 'Autre';

const kSexOptions = <RegOption>[
  RegOption('Masculin', 'Homme', 'Male'),
  RegOption('Féminin', 'Femme', 'Female'),
];

const kVocationalTrainingFunctionOptions = <RegOption>[
  RegOption('Promoteur / Fondateur', 'Promoteur / Fondateur', 'Promoter / Founder'),
  RegOption('Directeur du Centre', 'Directeur du Centre', 'Centre Director'),
  RegOption('Directeur des Études', 'Directeur des Études', 'Director of Studies'),
  RegOption('Responsable Pédagogique', 'Responsable Pédagogique', 'Head of Teaching'),
  RegOption('Responsable Administratif et Financier', 'Responsable Administratif et Financier', 'Administrative and Financial Officer'),
  RegOption('Surveillant Général', 'Surveillant Général', 'Discipline Master'),
  RegOption('Autre', 'Autre', 'Other'),
];

const kActivitySectorOptions = <RegOption>[
  RegOption('Primaire/ Primary', 'Primaire', 'Primary'),
  RegOption('Secondaire/ Secondary', 'Secondaire', 'Secondary'),
  RegOption('Tertiaire/ Tertiary', 'Tertiaire', 'Tertiary'),
];

const kEntityConfigs = <String, RegEntityConfig>{
  'enterprise': RegEntityConfig('enterprise', RegText('Entreprise', 'Company'), RegText('Identification de l\'entreprise', 'Company identification'), [
    RegField(key: 'companyName', label: RegText('Raison sociale', 'Company name'), hint: RegText('Nom légal de l\'entreprise', 'The company\'s legal name'), required: true, kind: 'text'),
    RegField(key: 'legalStatus', label: RegText('Statut juridique', 'Legal status'), required: true, kind: 'select', options: kLegalStatusOptions),
    RegField(key: 'taxNumber', label: RegText('N° contribuable (NIU)', 'Taxpayer no. (NIU)'), hint: RegText('Obligatoire. Sur la carte de contribuable ou l\'attestation de la DGI.', 'Required. On the taxpayer card or the DGI certificate.'), required: true, kind: 'text'),
    RegField(key: 'cnpsNumber', label: RegText('N° CNPS', 'CNPS no.'), hint: RegText('Obligatoire. Matricule employeur, sur l\'attestation d\'immatriculation CNPS.', 'Required. Employer number, on the CNPS registration certificate.'), required: true, kind: 'text'),
    RegField(key: 'mainActivity', label: RegText('Activité principale', 'Main activity'), required: true, kind: 'text'),
    RegField(key: 'activitySector', label: RegText('Secteur d\'activité', 'Business sector'), required: true, kind: 'select', options: kActivitySectorOptions, dropdown: true),
    RegField(key: 'branchId', label: RegText('Branche d\'activité', 'Branch of activity'), required: true, kind: 'branch'),
    RegField(key: 'address', label: RegText('Adresse du siège', 'Office address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
    RegField(key: 'socialCapital', label: RegText('Capital social (XAF)', 'Share capital (XAF)'), required: false, kind: 'number'),
    RegField(key: 'parentCompany', label: RegText('Maison mère', 'Parent company'), required: false, kind: 'text'),
    RegField(key: 'secondaryActivity', label: RegText('Activité secondaire', 'Secondary activity'), required: false, kind: 'text'),
  ]),
  'cooperative': RegEntityConfig('cooperative', RegText('Coopérative', 'Cooperative'), RegText('Identification de la coopérative', 'Cooperative identification'), [
    RegField(key: 'cooperativeName', label: RegText('Nom de la coopérative', 'Cooperative name'), required: true, kind: 'text'),
    RegField(key: 'cooperativeType', label: RegText('Type de coopérative', 'Cooperative type'), required: true, kind: 'select', options: kCooperativeTypeOptions),
    RegField(key: 'yearOfCreation', label: RegText('Année de création', 'Year established'), required: true, kind: 'year'),
    RegField(key: 'taxNumber', label: RegText('N° contribuable (NIU)', 'Taxpayer no. (NIU)'), hint: RegText('Obligatoire. Sur la carte de contribuable ou l\'attestation de la DGI.', 'Required. On the taxpayer card or the DGI certificate.'), required: true, kind: 'text'),
    RegField(key: 'cnpsNumber', label: RegText('N° CNPS', 'CNPS no.'), hint: RegText('Obligatoire. Matricule employeur, sur l\'attestation d\'immatriculation CNPS.', 'Required. Employer number, on the CNPS registration certificate.'), required: true, kind: 'text'),
    RegField(key: 'mainActivity', label: RegText('Activité principale', 'Main activity'), required: true, kind: 'text'),
    RegField(key: 'activitySector', label: RegText('Secteur d\'activité', 'Business sector'), required: true, kind: 'select', options: kActivitySectorOptions, dropdown: true),
    RegField(key: 'branchId', label: RegText('Branche d\'activité', 'Branch of activity'), required: true, kind: 'branch'),
    RegField(key: 'cooperativeHeadOffice', label: RegText('Adresse du siège', 'Office address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
  ]),
  'ctd': RegEntityConfig('ctd', RegText('CTD', 'RLA'), RegText('Identification de la CTD', 'RLA identification'), [
    RegField(key: 'ctdType', label: RegText('Type de CTD', 'RLA type'), required: true, kind: 'select', options: kCtdTypeOptions),
    RegField(key: 'ctdName', label: RegText('Nom de la CTD', 'RLA name'), hint: RegText('Région ou commune', 'Region or municipality'), required: true, kind: 'text'),
    RegField(key: 'yearOfCreation', label: RegText('Année de création', 'Year established'), required: true, kind: 'year'),
    RegField(key: 'taxNumber', label: RegText('N° contribuable (NIU)', 'Taxpayer no. (NIU)'), hint: RegText('Obligatoire. Sur la carte de contribuable ou l\'attestation de la DGI.', 'Required. On the taxpayer card or the DGI certificate.'), required: true, kind: 'text'),
    RegField(key: 'cnpsNumber', label: RegText('N° CNPS', 'CNPS no.'), hint: RegText('Obligatoire. Matricule employeur, sur l\'attestation d\'immatriculation CNPS.', 'Required. Employer number, on the CNPS registration certificate.'), required: true, kind: 'text'),
    RegField(key: 'activitySector', label: RegText('Secteur d\'activité', 'Business sector'), required: true, kind: 'select', options: kActivitySectorOptions, dropdown: true),
    RegField(key: 'branchId', label: RegText('Branche d\'activité', 'Branch of activity'), required: true, kind: 'branch'),
    RegField(key: 'address', label: RegText('Adresse du siège', 'Office address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
  ]),
  'ong': RegEntityConfig('ong', RegText('ONG', 'NGO'), RegText('Identification de l\'ONG', 'NGO identification'), [
    RegField(key: 'ngoName', label: RegText('Nom de l\'ONG', 'NGO name'), required: true, kind: 'text'),
    RegField(key: 'registrationNumber', label: RegText('N° d\'enregistrement', 'Registration no.'), hint: RegText('Numéro d\'agrément', 'Approval number'), required: true, kind: 'text'),
    RegField(key: 'taxNumber', label: RegText('N° contribuable (NIU)', 'Taxpayer no. (NIU)'), hint: RegText('Obligatoire. Sur la carte de contribuable ou l\'attestation de la DGI.', 'Required. On the taxpayer card or the DGI certificate.'), required: true, kind: 'text'),
    RegField(key: 'cnpsNumber', label: RegText('N° CNPS', 'CNPS no.'), hint: RegText('Obligatoire. Matricule employeur, sur l\'attestation d\'immatriculation CNPS.', 'Required. Employer number, on the CNPS registration certificate.'), required: true, kind: 'text'),
    RegField(key: 'yearOfCreation', label: RegText('Année de création', 'Year established'), required: true, kind: 'year'),
    RegField(key: 'mainMission', label: RegText('Mission principale', 'Main mission'), required: true, kind: 'text'),
    RegField(key: 'activitySector', label: RegText('Secteur d\'activité', 'Business sector'), required: true, kind: 'select', options: kActivitySectorOptions, dropdown: true),
    RegField(key: 'branchId', label: RegText('Branche d\'activité', 'Branch of activity'), required: true, kind: 'branch'),
    RegField(key: 'address', label: RegText('Adresse du siège', 'Office address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
  ]),
  'administration': RegEntityConfig('administration', RegText('Administration', 'Administration'), RegText('Identification de l\'administration', 'Administration identification'), [
    RegField(key: 'administrationName', label: RegText('Nom', 'Name'), required: true, kind: 'text'),
    RegField(key: 'sigle', label: RegText('Sigle', 'Acronym'), required: false, kind: 'text'),
    RegField(key: 'mainMission', label: RegText('Mission principale', 'Main mission'), required: true, kind: 'text'),
    RegField(key: 'activitySector', label: RegText('Secteur d\'activité', 'Business sector'), required: true, kind: 'select', options: kActivitySectorOptions, dropdown: true),
    RegField(key: 'branchId', label: RegText('Branche d\'activité', 'Branch of activity'), required: true, kind: 'branch'),
    RegField(key: 'address', label: RegText('Adresse du siège', 'Office address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
  ]),
  'projectProgram': RegEntityConfig('projectProgram', RegText('Projet, programme ou structure sous-tutelle', 'Project, programme or supervised structure'), RegText('Identification de l\'entité', 'Entity identification'), [
    RegField(key: 'projectNature', label: RegText('Type d\'entité', 'Type of entity'), required: true, kind: 'radio', options: kProjectNatureOptions),
    RegField(key: 'projectProgramName', label: RegText('Nom', 'Name'), required: true, kind: 'text'),
    RegField(key: 'sigle', label: RegText('Sigle', 'Acronym'), required: false, kind: 'text'),
    RegField(key: 'mainMission', label: RegText('Mission principale', 'Main mission'), required: true, kind: 'text'),
    RegField(key: 'activitySector', label: RegText('Secteur d\'activité', 'Business sector'), required: true, kind: 'select', options: kActivitySectorOptions, dropdown: true),
    RegField(key: 'branchId', label: RegText('Branche d\'activité', 'Branch of activity'), required: true, kind: 'branch'),
    RegField(key: 'address', label: RegText('Adresse du siège', 'Office address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
  ]),
  'vocationalTraining': RegEntityConfig('vocationalTraining', RegText('Centre de formation professionnelle (enquête ONEFOP)', 'Vocational training centre (ONEFOP survey)'), RegText('Identification du centre de formation', 'Training centre identification'), [
    RegField(key: 'centerName', label: RegText('Nom du CFP', 'VTC name'), required: true, kind: 'text'),
    RegField(key: 'sigle', label: RegText('Sigle', 'Acronym'), required: false, kind: 'text'),
    RegField(key: 'taxNumber', label: RegText('N° contribuable (NIU)', 'Taxpayer no. (NIU)'), hint: RegText('Obligatoire. Sur la carte de contribuable ou l\'attestation de la DGI.', 'Required. On the taxpayer card or the DGI certificate.'), required: true, kind: 'text'),
    RegField(key: 'cnpsNumber', label: RegText('N° CNPS', 'CNPS no.'), hint: RegText('Obligatoire. Matricule employeur, sur l\'attestation d\'immatriculation CNPS.', 'Required. Employer number, on the CNPS registration certificate.'), required: true, kind: 'text'),
    RegField(key: 'cfpType', label: RegText('Type de CFP', 'VTC type'), required: true, kind: 'select', options: kCfpTypeOptions),
    RegField(key: 'educationSystem', label: RegText('Ordre d\'enseignement', 'Education system'), required: true, kind: 'select', options: kEducationSystemOptions),
    RegField(key: 'functionalStatus', label: RegText('Situation du centre', 'Centre status'), required: true, kind: 'select', options: kFunctionalStatusOptions),
    RegField(key: 'authorizationStatus', label: RegText('Le centre est-il agréé ?', 'Does the centre have an authorization?'), required: true, kind: 'radio', options: kAuthorizationStatusOptions),
    RegField(key: 'authorizationYear', label: RegText('Année du dernier agrément', 'Year of last authorization'), required: true, kind: 'year', dependsOn: 'authorizationStatus', dependsValue: 'Oui/ Yes'),
    RegField(key: 'authorizationOrderNumber', label: RegText('N° de l\'arrêté d\'autorisation', 'Authorization order number'), required: true, kind: 'text', dependsOn: 'authorizationStatus', dependsValue: 'Oui/ Yes'),
    RegField(key: 'authorizationOrderDate', label: RegText('Date de l\'arrêté d\'autorisation', 'Authorization order date'), hint: RegText('Choisissez une date dans le calendrier ; elle sera enregistrée au format JJ/MM/AAAA.', 'Choose a date from the calendar; it will be saved as DD/MM/YYYY.'), required: true, kind: 'date', dependsOn: 'authorizationStatus', dependsValue: 'Oui/ Yes'),
    RegField(key: 'nonFunctionalReason', label: RegText('Raison', 'Reason'), required: true, kind: 'select', options: kNonFunctionalReasonOptions, dependsOn: 'functionalStatus', dependsValue: 'Non-fonctionnelle'),
    RegField(key: 'nonFunctionalReasonOther', label: RegText('Autre raison', 'Other reason'), required: true, kind: 'text', dependsOn: 'nonFunctionalReason', dependsValue: 'Autres'),
    RegField(key: 'yearOfCreation', label: RegText('Année d\'ouverture', 'Year opened'), required: true, kind: 'year'),
    RegField(key: 'address', label: RegText('Adresse du CFP', 'VTC address'), required: true, kind: 'text'),
    RegField(key: 'phone', label: RegText('Téléphone de l\'établissement', 'Establishment phone'), placeholder: RegText('Ex : 655000000', 'E.g. 655000000'), required: true, kind: 'tel'),
    RegField(key: 'phone2', label: RegText('Autre téléphone de l\'établissement', 'Other establishment phone'), required: false, kind: 'tel'),
    RegField(key: 'poBox', label: RegText('Boîte postale', 'P.O. box'), required: false, kind: 'text'),
    RegField(key: 'promoterName', label: RegText('Promoteur — Nom', 'Promoter — name'), required: true, kind: 'text'),
    RegField(key: 'promoterSex', label: RegText('Promoteur — Sexe', 'Promoter — sex'), required: true, kind: 'radio', options: kSexOptions),
    RegField(key: 'promoterPhone1', label: RegText('Promoteur — Tél. 1', 'Promoter — phone 1'), required: true, kind: 'tel'),
    RegField(key: 'promoterPhone2', label: RegText('Promoteur — Tél. 2', 'Promoter — phone 2'), required: false, kind: 'tel'),
  ]),
};

/// The respondent's function list for a type (react-web
/// getRespondentFunctionOptions); enterprise's when the type is unknown.
List<RegOption> respondentFunctionOptions(String? entityType) => switch (entityType) {
      'cooperative' => kCooperativeFunctionOptions,
      'administration' => kAdministrationFunctionOptions,
      'ctd' => kCtdFunctionOptions,
      'ong' => kOngFunctionOptions,
      'projectProgram' => kProjectProgramFunctionOptions,
      'vocationalTraining' => kVocationalTrainingFunctionOptions,
      _ => kEnterpriseFunctionOptions,
    };
