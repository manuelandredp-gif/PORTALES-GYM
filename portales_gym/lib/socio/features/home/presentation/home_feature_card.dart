import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeDestination {
  const HomeDestination(
    this.id,
    this.title,
    this.description,
    this.icon,
    this.image,
    this.route, {
    this.branch = false,
  });
  final String id, title, description, image, route;
  final IconData icon;
  final bool branch;
  void open(BuildContext context) {
    if (branch) {
      context.go(route);
    } else {
      context.push(route);
    }
  }
}

const homeDestinations = [
  HomeDestination(
    'routines',
    'Entrenamiento',
    'Ejercicios, demostraciones y registro de series',
    Icons.fitness_center,
    'assets/images/home-routines.webp',
    '/rutinas',
    branch: true,
  ),
  HomeDestination(
    'nutrition',
    'Alimentación',
    'Plan diario, recetas y alimentos disponibles',
    Icons.restaurant_outlined,
    'assets/images/home-meals.webp',
    '/nutricion',
    branch: true,
  ),
  HomeDestination(
    'progress',
    'Progreso',
    'Peso, medidas, fotos e historial',
    Icons.bar_chart_rounded,
    'assets/images/home-progress.webp',
    '/progreso',
    branch: true,
  ),
  HomeDestination(
    'attendance',
    'Mi constancia',
    'Asistencias, calendario y racha',
    Icons.calendar_month_outlined,
    'assets/images/home-attendance.webp',
    '/asistencia',
  ),
  HomeDestination(
    'card',
    'Mi tarjeta',
    'Tu QR y vigencia de membresía',
    Icons.qr_code_rounded,
    'assets/images/home-membership.webp',
    '/tarjeta',
  ),
  HomeDestination(
    'achievements',
    'Logros',
    'Tus metas, medallas y reconocimientos',
    Icons.emoji_events_outlined,
    'assets/images/home-achievements.webp',
    '/logros',
    branch: true,
  ),
  HomeDestination(
    'notices',
    'Avisos',
    'Novedades y comunicados del gimnasio',
    Icons.campaign_outlined,
    'assets/images/home-notices.webp',
    '/avisos',
  ),
  HomeDestination(
    'profile',
    'Perfil',
    'Tus datos, preferencias y privacidad',
    Icons.person_outline,
    'assets/images/home-profile.webp',
    '/perfil',
    branch: true,
  ),
];
