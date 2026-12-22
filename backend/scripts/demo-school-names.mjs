// Fictional roster, indexed by the stable group and admission slot, not list order.
const groups = [
  ['Zahra Juma', 'Hamza Salum', 'Halima Omar', 'Bilal Musa', 'Hawa Said', 'Idris Rashid'],
  ['Salma Ally', 'Imran Bakari', 'Maryam Issa', 'Anwar Khalfan', 'Saida Selemani', 'Faraji Hamis'],
  ['Rehema Khamis', 'Ilyas Athumani', 'Nadia Rajabu', 'Amani Shabani', 'Safiya Ramadhani', 'Adil Mussa'],
];

export function demoStudentName(group, slot) {
  const name = groups[group - 1]?.[slot - 1];
  if (!name) throw new Error('Unknown demo roster slot.');
  return name;
}

export const schoolStaff = {
  'schooladmin@afaq.test': ['ADMIN', 'Neema Salim', 'Demo School Admin'],
  'quran.teacher@afaq.test': ['TEACHER', 'Abdallah Omar', 'Demo Quran Teacher'],
};
