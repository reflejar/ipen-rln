import { getStoryblokApi } from "@/app/layout";
import { ISbStoriesParams, ISbStoryData } from "@storyblok/react/rsc";

export async function fetchPublishedStories(): Promise<ISbStoryData[]> {
  const storyblokApi = getStoryblokApi();
  const params: ISbStoriesParams = {
    version: "published",
    excluding_fields: "body,_editable,_uid",
    sort_by: "created_at:desc",
  };

  return storyblokApi.getAll("cdn/stories", params);
}
