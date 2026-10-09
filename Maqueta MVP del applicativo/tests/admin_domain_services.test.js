const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const MemberAdherenceService = require('../src/domain/services/MemberAdherenceService');
const NoticeAudienceService = require('../src/domain/services/NoticeAudienceService');
const OccupancyService = require('../src/domain/services/OccupancyService');

describe('MemberAdherenceService - adherencia y recencia', () => {
  it('clasifica la adherencia en alta (>=75), media (>=50) y baja', () => {
    assert.equal(MemberAdherenceService.level(92), 'alta');
    assert.equal(MemberAdherenceService.level(75), 'alta');
    assert.equal(MemberAdherenceService.level(69), 'media');
    assert.equal(MemberAdherenceService.level(50), 'media');
    assert.equal(MemberAdherenceService.level(41), 'baja');
  });

  it('detecta visitas recientes y de alerta por la etiqueta relativa', () => {
    assert.equal(MemberAdherenceService.visitRecency('Hoy'), 'reciente');
    assert.equal(MemberAdherenceService.visitRecency('Ayer'), 'reciente');
    assert.equal(MemberAdherenceService.visitRecency('Hace 9 días'), 'alerta');
    assert.equal(MemberAdherenceService.visitRecency('Hace 14 días'), 'alerta');
    assert.equal(MemberAdherenceService.visitRecency('Hace 3 días'), 'normal');
  });
});

describe('NoticeAudienceService - audiencia y lectura de avisos', () => {
  const counts = { total: 412, active: 381, atRisk: 31 };
  it('devuelve el tamaño de audiencia por público', () => {
    assert.equal(NoticeAudienceService.audienceSize('Todos los socios', counts), 412);
    assert.equal(NoticeAudienceService.audienceSize('Solo activos', counts), 381);
    assert.equal(NoticeAudienceService.audienceSize('En riesgo de baja', counts), 31);
  });
  it('calcula la tasa de lectura y devuelve 0 para borradores sin alcance', () => {
    assert.equal(NoticeAudienceService.readRatePct(268, 412), 65);
    assert.equal(NoticeAudienceService.readRatePct(0, 0), 0);
  });
});

describe('OccupancyService - afluencia por hora', () => {
  it('clasifica pico (>50), alta (>30) y baja', () => {
    assert.equal(OccupancyService.level(64), 'pico');
    assert.equal(OccupancyService.level(51), 'pico');
    assert.equal(OccupancyService.level(44), 'alta');
    assert.equal(OccupancyService.level(30), 'baja');
    assert.equal(OccupancyService.level(9), 'baja');
  });
});
