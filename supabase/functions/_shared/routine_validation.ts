export type RoutineDay={name:string;exercise_ids:string[];sets:number;reps:number;rest_seconds:number};
export function validateRoutine(value:unknown,allowed:Set<string>,days:number):RoutineDay[]{
 if(!value||typeof value!=='object'||!Array.isArray((value as {days?:unknown}).days))throw new Error('Formato inválido');
 const rows=(value as {days:unknown[]}).days;
 if(rows.length!==days)throw new Error('Número de días inválido');
 return rows.map((row)=>{
  if(!row||typeof row!=='object')throw new Error('Día inválido');
  const d=row as RoutineDay;
  if(typeof d.name!=='string'||d.name.length<2||d.name.length>80||!Array.isArray(d.exercise_ids)
   ||d.exercise_ids.length<2||d.exercise_ids.length>8||new Set(d.exercise_ids).size!==d.exercise_ids.length
   ||d.exercise_ids.some((id)=>!allowed.has(id))||!Number.isInteger(d.sets)||d.sets<1||d.sets>6
   ||!Number.isInteger(d.reps)||d.reps<1||d.reps>30||!Number.isInteger(d.rest_seconds)||d.rest_seconds<30||d.rest_seconds>300)throw new Error('Prescripción fuera de catálogo o rango');
  return {name:d.name,exercise_ids:[...d.exercise_ids],sets:d.sets,reps:d.reps,rest_seconds:d.rest_seconds};
 });
}
