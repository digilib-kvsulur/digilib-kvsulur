const flakes = Array.from({ length: 34 }, (_, index) => ({
  left: `${(index * 37 + 5) % 100}%`,
  delay: `${-((index * 13) % 18)}s`,
  duration: `${13 + ((index * 7) % 12)}s`,
  size: `${5 + ((index * 11) % 7)}px`,
}));

export default function ChristmasDashboardEffects() {
  const now = new Date();
  const isHolidaySeason = now.getMonth() === 11 || (now.getMonth() === 0 && now.getDate() <= 6);

  if (!isHolidaySeason) return null;

  return (
    <>
      <div className="christmas-snow" aria-hidden="true">
        {flakes.map((flake, index) => (
          <span key={index} style={{ left: flake.left, animationDelay: flake.delay, animationDuration: flake.duration, width: flake.size, height: flake.size }} />
        ))}
      </div>
    </>
  );
}
