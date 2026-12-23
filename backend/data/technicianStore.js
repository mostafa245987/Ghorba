const fs = require('fs').promises;
const path = require('path');

const DATA_FILE = path.join(__dirname, 'technicians.json');

// طابور بسيط عشان لو طلبين تعديل وصلوا مع بعض مفيش واحد يمسح شغل التاني
let writeQueue = Promise.resolve();

async function readAllTechnicians() {
  const raw = await fs.readFile(DATA_FILE, 'utf8');
  return JSON.parse(raw);
}

async function writeAllTechnicians(technicians) {
  const jsonText = JSON.stringify(technicians, null, 2);
  await fs.writeFile(DATA_FILE, jsonText + '\n', 'utf8');
}

async function getTechnicianById(id) {
  const technicians = await readAllTechnicians();
  return technicians.find((tech) => tech.id === id) || null;
}

function updateTechnicianFavorite(id, requestedState) {
  // بنستنى أي عملية كتابة شغالة قبل ما نبدأ التعديل الجديد
  const operation = writeQueue.then(async () => {
    const technicians = await readAllTechnicians();
    const index = technicians.findIndex((tech) => tech.id === id);

    if (index === -1) {
      return null;
    }

    const currentState = Boolean(technicians[index].isFavorited);
    const nextState =
      typeof requestedState === 'boolean' ? requestedState : !currentState;

    technicians[index].isFavorited = nextState;
    await writeAllTechnicians(technicians);

    return {
      technicianId: technicians[index].id,
      isFavorited: nextState,
    };
  });

  // نحافظ على استمرار الطابور حتى لو عملية فشلت
  writeQueue = operation.catch(() => {});

  return operation;
}

module.exports = {
  getTechnicianById,
  updateTechnicianFavorite,
};
