import Hero from "@/components/articulos/Hero";
import { fetchPublishedStories } from "@/lib/storyblok";

export default async function Articulos() {
  const stories = await fetchPublishedStories();

  if (stories.length === 0) {
    return (
      <section className="min-h-screen flex flex-col items-center justify-center text-center px-4">
        <h2 className="text-3xl font-semibold mb-4">
          No hay artículos cargados
        </h2>
        <p className="text-lg text-gray-600 max-w-md">
          Todavía no se publicaron historias. Volvé pronto para ver las
          novedades.
        </p>
      </section>
    );
  }

  return (
    <div className="md:pt-[calc(theme(height.nav)+1.5rem)] pt-[calc(theme(height.navMobile)+1.5rem)] bg-[url('/img/bg-articulos.webp')] bg-contain bg-no-repeat bg-[center_top_-2rem] md:bg-[center_top_-11rem] lg:bg-[center_top_-16rem] xl:bg-[center_top_-25rem] 2xl:bg-[center_top_-30rem]">
      <Hero articles={stories} />
    </div>
  );
}
