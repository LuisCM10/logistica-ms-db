import { ClipboardList } from 'lucide-react';
import ModulePlaceholder from './ModulePlaceholder.jsx';

export default function Auditoria() {
  return (
    <ModulePlaceholder
      title="Auditoría"
      description="La vista de auditoría y la aplicación de permisos en el servidor están pendientes de integración."
      Icon={ClipboardList}
    />
  );
}
