import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";

export function useLibraryMapVisibility() {
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    let active = true;
    supabase
      .from("system_settings")
      .select("value")
      .eq("key", "library_map_visible_to_students")
      .maybeSingle()
      .then(
        ({ data }) => {
          if (active) setVisible(data?.value === true || data?.value === "true");
        },
        () => {
        if (active) setVisible(false);
        },
      );

    return () => { active = false; };
  }, []);

  return visible;
}
