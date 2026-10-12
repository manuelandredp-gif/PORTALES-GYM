import {validateRoutine} from './routine_validation.ts';
const valid={days:[{name:'Día 1',exercise_ids:['a','b'],sets:3,reps:10,rest_seconds:90}]};
Deno.test('acepta exclusivamente ejercicios del catálogo',()=>{
 if(validateRoutine(valid,new Set(['a','b']),1).length!==1)throw new Error('No acepta válido');
});
Deno.test('rechaza IDs de otro gimnasio, duplicados, exceso y números no finitos',()=>{
 for(const changed of [{exercise_ids:['a','foreign']},{exercise_ids:['a','a']},{sets:999},{reps:Infinity},{rest_seconds:-1}]){
   let rejected=false;try{validateRoutine({days:[{...valid.days[0],...changed}]},new Set(['a','b']),1);}catch{rejected=true;}
   if(!rejected)throw new Error('Aceptó una prescripción inválida');
 }
});
