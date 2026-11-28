import { TriangleAlert } from 'lucide-react';
import ModulePlaceholder from './ModulePlaceholder.jsx';

export default function Incidencias() {
  return (
    <ModulePlaceholder
      title="Incidencias"
      description="El registro y seguimiento de incidencias está pendiente de integración."
      Icon={TriangleAlert}
    />
  );
}
