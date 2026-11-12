export type RoutineDay={name:string;exercise_ids:string[];sets:number;reps:number;rest_seconds:number};
export type RoutineExercise={id:string;zone:string;equipment:string;source_id?:string|null};
const mobilityIds=new Set(['base-scapula','base-wall-slide']);
export function eligibleRoutineCatalog(catalog:RoutineExercise[],operational:Set<string>):RoutineExercise[]{
 return catalog.filter(e=>e.equipment==='peso_corporal'||operational.has(e.id));
}
export function validateRoutine(value:unknown,allowed:Set<string>,days:number,catalog?:ReadonlyMap<string,RoutineExercise>):RoutineDay[]{
 if(!Number.isInteger(days)||days<1||days>7)throw new Error('Frecuencia inválida');
 if(!value||typeof value!=='object'||!Array.isArray((value as {days?:unknown}).days))throw new Error('Formato inválido');
 const rows=(value as {days:unknown[]}).days;
 if(rows.length!==days)throw new Error('Número de días inválido');
 const result=rows.map((row)=>{
  if(!row||typeof row!=='object')throw new Error('Día inválido');
  const d=row as RoutineDay;
  if(typeof d.name!=='string'||d.name.length<2||d.name.length>80||!Array.isArray(d.exercise_ids)
   ||d.exercise_ids.length<2||d.exercise_ids.length>8||new Set(d.exercise_ids).size!==d.exercise_ids.length
   ||d.exercise_ids.some((id)=>!allowed.has(id))||!Number.isInteger(d.sets)||d.sets<1||d.sets>6
   ||!Number.isInteger(d.reps)||d.reps<1||d.reps>30||!Number.isInteger(d.rest_seconds)||d.rest_seconds<30||d.rest_seconds>300)throw new Error('Prescripción fuera de catálogo o rango');
  return {name:d.name,exercise_ids:[...d.exercise_ids],sets:d.sets,reps:d.reps,rest_seconds:d.rest_seconds};
 });
 if(catalog){
  const frequency=new Map<string,number>();
  for(const day of result){
   // Conservative bootstrap guard, not a universal maximum for coached plans.
   if(day.sets*day.exercise_ids.length>24)throw new Error('Volumen diario requiere revisión');
   const zones=new Set(day.exercise_ids.map(id=>catalog.get(id))
     .filter((e):e is RoutineExercise=>!!e&&!mobilityIds.has(e.source_id??''))
     .map(e=>e.zone));
   for(const zone of zones)frequency.set(zone,(frequency.get(zone)??0)+1);
  }
  for(const zone of ['pecho','espalda','piernas']){
   if((frequency.get(zone)??0)<Math.min(2,days))throw new Error('Cobertura semanal insuficiente');
  }
 }
 return result;
}
