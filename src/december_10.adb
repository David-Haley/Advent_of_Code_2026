with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Vectors;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Containers.Synchronized_Queue_Interfaces;
with Ada.Containers.Unbounded_Synchronized_Queues;
with Ada.Containers.Hashed_Maps;
with Interfaces;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_10 is

   type Mine_Elements is (Crystal, Path, Shelter);

   subtype Ordinates is Natural; -- Provides a guard band one element wide.
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
      (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   package Mine_Maps is new
     Ada.Containers.Ordered_Maps (Coordinates, Mine_Elements);
   use Mine_Maps;

   package Coordinste_Sets is new Ada.Containers.Ordered_Sets (Coordinates);
   use Coordinste_Sets;

   subtype Distances is Natural;

   pragma Warnings (Off, "*not referenced*");
   type Directions is (Up, Down, Left, Right);
   pragma Warnings (On, "*not referenced*");
   subtype Offset_Ordinates is Integer range -1 .. 1;
   type Offset_Coordinates is record
      X, Y : Offset_Ordinates;
   end record; -- Offset_Coordinates
   Offset : constant array (Directions) of Offset_Coordinates :=
     [(0, -1), (0, 1), (-1, 0), (1, 0)];

   function "+" (Left : Coordinates;
                 Right : Offset_Coordinates) return Coordinates is
      ((Left.X + Right.X, Left.Y + Right.Y));

   type Shelter_indices is new Positive;
   package Shelter_Lists is new
     Ada.Containers.Vectors (Shelter_indices, Coordinates);
   use Shelter_Lists;

   type Robot_Indices is new Positive;
   --  The initial declaration of Robots allowed for access to more than one
   --  shelter which appeared to be implied in that the possibility of robots
   --  colloding was alluded to. In the example and my input it would appear
   --  that the robots ate isolated from each other and have exactly one
   --  possible shelter.
   type Robots is record
      Start : Coordinates;
      Shelter_Index : Shelter_indices;
      Distance : Distances;
   end record; -- Robots
   package Robot_Lists is new Ada.Containers.Vectors (Robot_Indices, Robots);
   use Robot_Lists;

   type Region_Element is record
      Mine_Map : Mine_Maps.Map := Mine_Maps.Empty_Map;
      Robot_List : Robot_Lists.Vector;
      Shelter_List : Shelter_Lists.Vector;
      Instructions : Distances := 0;
   end record; -- Region_Element

   package Region_Lists is new
     Ada.Containers.Doubly_Linked_Lists (Region_Element);
   use Region_Lists;

   subtype Large_Positive is Long_Long_Integer
     range 1 .. Long_Long_Integer'Last;

   procedure Read_Input  (Region_List : out Region_Lists.List) is

      --  The input consists of the following:
      --  '#' Crystal
      --  '.' Path
      --  '@' The initial position of a robot
      --  'S' The position of a safe shelter
      --  The Mine_Map is populated with the positions of crystal, path and
      --  safe shelter. The initial position of a robot is Path.
      --  The robot list is created with only the Start position known.
      --  The shelter list is populated with shelter positions.
      --  The robots and shelters are individually indexed so thay can be
      --  referred toindividually.
      --  The input consists of several Regions.

      Input_File : File_Type;
      Text : Unbounded_String;
      Region : Region_Element;
      Y : Ordinates := 1;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_10.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Clear (Region_List);
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         if Length (Text) = 0 then
            --  Blank line, end of region
            if not Is_Empty (Region.Mine_Map) then
               Append (Region_List, Region);
            end if; -- not Is_Empty (Region.Mine_Map)
            Region := (others => <>);
            Y := 1;
         else
            for X in Positive range 1 .. Length (Text) loop
               case Element (Text, X) is
                  when '#' =>
                     Insert (Region.Mine_Map, (X, Y), Crystal);
                  when '.' =>
                     Insert (Region.Mine_Map, (X, Y), Path);
                  when '@' =>
                     Insert (Region.Mine_Map, (X, Y), Path);
                     Append (Region.Robot_List,
                             Robots'(Start => (X, Y), others => <>));
                  when 'S' =>
                     Insert (Region.Mine_Map, (X, Y), Shelter);
                     Append (Region.Shelter_List, Coordinates'(X, Y));
                  when ASCII.CR =>
                     null; -- Tolerate CR LF line endings
                  when others =>
                     raise Data_Error with "Found illegal character '" &
                       Element (Text, X) & "' at (" & X'Img & ',' & Y'Img &
                       ')';
               end case; -- Element (Text, X)
            end loop; -- X in Positive range 1 .. Length (Text)
            Y := @ + 1;
         end if; -- Length (Text) = 0
      end loop; -- not End_Of_File (Input_File)
      if not Is_Empty (Region.Mine_Map) then
         Append (Region_List, Region);
      end if; -- not Is_Empty (Region.Mine_Map)
      Close (Input_File);
   end Read_Input;

   function Part_One (Region_List : in out Region_Lists.List)
                      return Large_Positive is

      function Find_Shelter (P : in Coordinates;
                             Shelter_List : in Shelter_Lists.Vector)
                             return Shelter_indices is

         Result : Shelter_indices := First_Index (Shelter_List);

      begin -- Find_Shelter
         while Result <= Last_Index (Shelter_List) and then
           P /= Shelter_List (Result)
         loop
            Result := @ + 1;
         end loop; -- Result <= Last_Index (Shelter_List) and then
         if Result > Last_Index (Shelter_List) then
            raise Program_Error with "No shelter at :" & P'Img;
         end if; -- Result > Last_Index (Shelter_List)
         return Result;
      end Find_Shelter;

      procedure Find_Path (Mine_Map : in Mine_Maps.Map;
                           Shelter_List : in Shelter_Lists.Vector;
                           Robot : in out Robots) is

         type Q_Elements is record
            Position : Coordinates;
            Distance : Distances := 0;
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);
         use Queues;

         Visited : Coordinste_Sets.Set := Coordinste_Sets.Empty_Set;
         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         Np : Coordinates;
         Found : Boolean := False;

      begin -- Find_Path
         Current.Position := Robot.Start;
         Include (Visited, Robot.Start);
         Search_Q.Enqueue (Current);
         while Search_Q.Current_Use > 0 and then not Found loop
            Search_Q.Dequeue (Current);
            Found := Mine_Map (Current.Position) = Shelter;
            if Found then
               Robot.Shelter_Index :=
                 Find_Shelter (Current.Position, Shelter_List);
               Robot.Distance := Current.Distance;
            else
               --  Contiue searching
               for Dn in Directions loop
                  Np := Current.Position + Offset (Dn);
                  if Contains (Mine_Map, Np) and then
                    not Contains (Visited, Np) and then
                    Mine_Map (Np) /= Crystal
                  then
                     Next.Position := Np;
                     Next.Distance := Current.Distance + 1;
                     Include (Visited, Np);
                     Search_Q.Enqueue (Next);
                  end if; -- Contains (Mine_Map, Nr) and then ...
               end loop; -- Dn in Directions
            end if; -- Mine_Map (Cr) = Shelter
         end loop;
      end Find_Path;

      Instruction_Count : Large_Positive := 1;

   begin -- Part_One
      for Region of Region_List loop
         Region.Instructions := 0;
         for Robot of Region.Robot_List loop
            Find_Path (Region.Mine_Map, Region.Shelter_List, Robot);
            Region.Instructions := @ + Robot.Distance;
            --  This assumes no conflict between robots and all the shortest
            --  path can be used;
         end loop; -- Robot of Region.Robot_List
         Instruction_Count := @ * Large_Positive (Region.Instructions);
      end loop; -- Region of Region_List
      return Instruction_Count;
   end Part_One;

   function Part_Two (Region_List : in out Region_Lists.List)
                      return Large_Positive is

      --  Part two strategy, for each region do an A* search over the combined
      --  state of all robots. Every robot executes every instruction,
      --  including robots already in a shelter. The combined state is packed
      --  into a single number. The heuristic is the largest distance of any
      --  robot from its shelter; since one instruction moves each robot at
      --  most one step it never overestimates. The search terminates when all
      --  robots are in their shelters at the same time.

      procedure Search (This_Region : in out Region_Element) is

         --  Each robot is modelled independently as a small graph of the
         --  cells it can reach, with a move table and the distance from each
         --  cell to its shelter. Robots with identical models move
         --  identically, so only one copy of each is kept. The combined state
         --  of all robots is packed into a single mixed radix number, and an
         --  A* search is used with the heuristic being the largest distance
         --  of any robot from its shelter. A single instruction moves each
         --  robot at most one step, so the heuristic is admissible and
         --  consistent.

         use type Interfaces.Unsigned_64;

         subtype Codes is Interfaces.Unsigned_64;
         subtype Cell_Ids is Natural;

         type Moves is array (Directions) of Cell_Ids;

         package Move_Tables is new Ada.Containers.Vectors (Cell_Ids, Moves);
         package Dist_Tables is new
           Ada.Containers.Vectors (Cell_Ids, Distances);
         package Cell_Lists is new
           Ada.Containers.Vectors (Cell_Ids, Coordinates);
         package Cell_Maps is new
           Ada.Containers.Ordered_Maps (Coordinates, Cell_Ids);
         package Id_Lists is new Ada.Containers.Vectors (Natural, Cell_Ids);

         type Robot_Models is record
            Move_Table : Move_Tables.Vector;
            Dist : Dist_Tables.Vector;
            Start_Cell : Cell_Ids := 0;
            Size : Codes := 1;
            Radix : Codes := 1;
         end record; -- Robot_Models

         type Model_Indices is new Positive;
         package Model_Lists is new
           Ada.Containers.Vectors (Model_Indices, Robot_Models);

         package Signature_Sets is new
           Ada.Containers.Ordered_Sets (Unbounded_String);

         procedure Build_Model (Robot : in Robots;
                                Model : out Robot_Models;
                                Signature : out Unbounded_String) is

            Shelter_P : constant Coordinates :=
              This_Region.Shelter_List (Robot.Shelter_Index);
            Cell_Map : Cell_Maps.Map;
            Cell_List : Cell_Lists.Vector;
            Head : Cell_Ids := 0;
            P, Np : Coordinates;
            Next_Move : Moves;
            Queue : Id_Lists.Vector;
            Shelter_Cell, Cell : Cell_Ids;

         begin -- Build_Model
            --  Number the reachable cells in BFS order from the start
            Cell_Maps.Insert (Cell_Map, Robot.Start, 0);
            Cell_Lists.Append (Cell_List, Robot.Start);
            while Head <= Cell_Lists.Last_Index (Cell_List) loop
               P := Cell_List (Head);
               for D in Directions loop
                  Np := P + Offset (D);
                  if Contains (This_Region.Mine_Map, Np) and then
                    This_Region.Mine_Map (Np) /= Crystal and then
                    not Cell_Maps.Contains (Cell_Map, Np)
                  then
                     Cell_Maps.Insert (Cell_Map, Np,
                                       Cell_Lists.Last_Index (Cell_List) + 1);
                     Cell_Lists.Append (Cell_List, Np);
                  end if; -- Contains (This_Region.Mine_Map, Np) and then ...
               end loop; -- D in Directions
               Head := @ + 1;
            end loop; -- Head <= Cell_Lists.Last_Index (Cell_List)
            if not Cell_Maps.Contains (Cell_Map, Shelter_P) then
               raise Data_Error with "Shelter not reachable from robot at" &
                 Robot.Start'Img;
            end if; -- not Cell_Maps.Contains (Cell_Map, Shelter_P)
            Model := (others => <>);
            Model.Size := Codes (Cell_Lists.Length (Cell_List));
            Signature := Null_Unbounded_String;
            --  Move table and signature
            for Id in Cell_Ids range 0 .. Cell_Lists.Last_Index (Cell_List)
            loop
               P := Cell_List (Id);
               for D in Directions loop
                  Np := P + Offset (D);
                  if Cell_Maps.Contains (Cell_Map, Np) then
                     Next_Move (D) := Cell_Map (Np);
                  else
                     Next_Move (D) := Id;
                  end if; -- Cell_Maps.Contains (Cell_Map, Np)
               end loop; -- D in Directions
               Move_Tables.Append (Model.Move_Table, Next_Move);
               Dist_Tables.Append (Model.Dist, Distances'Last);
               Signature := @ & Integer'Image (P.X - Robot.Start.X) &
                 Integer'Image (P.Y - Robot.Start.Y) & ';';
            end loop; -- Id in Cell_Ids range 0 .. Cell_Lists.Last_Index ...
            Signature := @ & 'S' &
              Integer'Image (Shelter_P.X - Robot.Start.X) &
              Integer'Image (Shelter_P.Y - Robot.Start.Y);
            --  Distance of every cell from the shelter
            Shelter_Cell := Cell_Map (Shelter_P);
            Model.Dist (Shelter_Cell) := 0;
            Id_Lists.Append (Queue, Shelter_Cell);
            Head := 0;
            while Head <= Id_Lists.Last_Index (Queue) loop
               Cell := Queue (Head);
               for D in Directions loop
                  if Model.Dist (Model.Move_Table (Cell) (D)) = Distances'Last
                  then
                     Model.Dist (Model.Move_Table (Cell) (D)) :=
                       Model.Dist (Cell) + 1;
                     Id_Lists.Append (Queue, Model.Move_Table (Cell) (D));
                  end if; -- Model.Dist (Model.Move_Table (Cell) (D)) = ...
               end loop; -- D in Directions
               Head := @ + 1;
            end loop; -- Head <= Id_Lists.Last_Index (Queue)
         end Build_Model;

         Model_List : Model_Lists.Vector;
         Signature_Set : Signature_Sets.Set;
         Model : Robot_Models;
         Signature : Unbounded_String;
         Radix : Codes := 1;
         Total : Natural := 0;

      begin -- Search
         for Robot of This_Region.Robot_List loop
            Build_Model (Robot, Model, Signature);
            if not Signature_Sets.Contains (Signature_Set, Signature) then
               Signature_Sets.Insert (Signature_Set, Signature);
               if Model.Size > Codes'Last / Radix then
                  raise Data_Error with "State space too large to encode";
               end if; -- Model.Size > Codes'Last / Radix
               Model.Radix := Radix;
               Radix := @ * Model.Size;
               Total := @ + Natural (Model.Size);
               Model_Lists.Append (Model_List, Model);
            end if; -- not Signature_Sets.Contains (Signature_Set, Signature)
         end loop; -- Robot of This_Region.Robot_List

         declare -- A* search over flattened tables

            N : constant Model_Indices := Model_Lists.Last_Index (Model_List);

            subtype Global_Ids is Natural range 0 .. Total - 1;
            type Robot_Values is array (Model_Indices range 1 .. N) of Codes;
            type Cell_Arrays is array (Model_Indices range 1 .. N) of
              Global_Ids;

            Move : array (Global_Ids, Directions) of Global_Ids;
            Dist : array (Global_Ids) of Distances;
            Base, Size, Place : Robot_Values;

            function Hash (Code : Codes) return Hash_Type is
              (Hash_Type'Mod (Interfaces.Shift_Right
               (Code * 16#9E37_79B9_7F4A_7C15#, 32)));

            package Best_G_Maps is new
              Ada.Containers.Hashed_Maps (Codes, Distances, Hash, "=");

            package Code_Lists is new Ada.Containers.Vectors (Positive, Codes);

            package Bucket_Lists is new
              Ada.Containers.Vectors (Distances, Code_Lists.Vector,
                                      Code_Lists."=");

            procedure Decode (Code : in Codes; Cells : out Cell_Arrays) is

               C : Codes := Code;

            begin -- Decode
               for I in Cells'Range loop
                  Cells (I) := Global_Ids (Base (I) + C mod Size (I));
                  C := C / Size (I);
               end loop; -- I in Cells'Range
            end Decode;

            function Encode (Cells : in Cell_Arrays) return Codes is

               Result : Codes := 0;

            begin -- Encode
               for I in Cells'Range loop
                  Result := @ + (Codes (Cells (I)) - Base (I)) * Place (I);
               end loop; -- I in Cells'Range
               return Result;
            end Encode;

            function Heuristic (Cells : in Cell_Arrays) return Distances is

               Result : Distances := 0;

            begin -- Heuristic
               for I in Cells'Range loop
                  Result := Distances'Max (@, Dist (Cells (I)));
               end loop; -- I in Cells'Range
               return Result;
            end Heuristic;

            Bucket_List : Bucket_Lists.Vector;
            Best_G : Best_G_Maps.Map;

            procedure Push (F : in Distances; Code : in Codes) is

            begin -- Push
               while Bucket_Lists.Is_Empty (Bucket_List) or else
                 Bucket_Lists.Last_Index (Bucket_List) < F
               loop
                  Bucket_Lists.Append (Bucket_List, Code_Lists.Empty_Vector);
               end loop; -- Bucket_Lists.Is_Empty (Bucket_List) or else ...
               Code_Lists.Append (Bucket_List (F), Code);
            end Push;

            Cells, Next_Cells : Cell_Arrays;
            Code, Next_Code : Codes;
            F, G, H : Distances;
            Pos : Best_G_Maps.Cursor;
            Found : Boolean := False;
            B : Natural := 0;
            I : Model_Indices := 1;

         begin -- A* search
            for M of Model_List loop
               Base (I) := Codes (B);
               Size (I) := M.Size;
               Place (I) := M.Radix;
               for L in Cell_Ids range 0 .. Natural (M.Size) - 1 loop
                  for D in Directions loop
                     Move (B + L, D) := B + M.Move_Table (L) (D);
                  end loop; -- D in Directions
                  Dist (B + L) := M.Dist (L);
               end loop; -- L in Cell_Ids range 0 .. Natural (M.Size) - 1
               Cells (I) := B + M.Start_Cell;
               B := @ + Natural (M.Size);
               I := I + 1;
            end loop; -- M of Model_List
            Code := Encode (Cells);
            F := Heuristic (Cells);
            Best_G_Maps.Insert (Best_G, Code, 0);
            Push (F, Code);
            while not Found and then F <= Bucket_Lists.Last_Index (Bucket_List)
            loop
               if Code_Lists.Is_Empty (Bucket_List (F)) then
                  F := @ + 1;
               else
                  Code := Code_Lists.Last_Element (Bucket_List (F));
                  Code_Lists.Delete_Last (Bucket_List (F));
                  G := Best_G (Code);
                  Decode (Code, Cells);
                  H := Heuristic (Cells);
                  if G + H = F then -- not a stale entry
                     if H = 0 then
                        Found := True;
                        This_Region.Instructions := G;
                     else
                        for D in Directions loop
                           for R in Cells'Range loop
                              Next_Cells (R) := Move (Cells (R), D);
                           end loop; -- R in Cells'Range
                           Next_Code := Encode (Next_Cells);
                           Pos := Best_G_Maps.Find (Best_G, Next_Code);
                           if not Best_G_Maps.Has_Element (Pos) then
                              Best_G_Maps.Insert (Best_G, Next_Code, G + 1);
                              Push (G + 1 + Heuristic (Next_Cells), Next_Code);
                           elsif G + 1 < Best_G_Maps.Element (Pos) then
                              Best_G_Maps.Replace_Element (Best_G, Pos, G + 1);
                              Push (G + 1 + Heuristic (Next_Cells), Next_Code);
                           end if; -- not Best_G_Maps.Has_Element (Pos)
                        end loop; -- D in Directions
                     end if; -- H = 0
                  end if; -- G + H = F
               end if; -- Code_Lists.Is_Empty (Bucket_List (F))
            end loop; -- not Found and then F <= Bucket_Lists.Last_Index ...
            if not Found then
               raise Data_Error with "No Solution for this region";
            end if; -- not Found
         end; -- A* search
      end Search;

      Instruction_Count : Large_Positive := 1;

   begin -- Part_Two
      for Region of Region_List loop
         Search (Region);
         Instruction_Count := @ * Large_Positive (Region.Instructions);
      end loop; -- R of Region_List
      return Instruction_Count;
   end Part_Two;

   Region_List : Region_Lists.List;

begin -- December_10
   Read_Input (Region_List);
   Put_Line ("Part One :" & Part_One (Region_List)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two :" & Part_Two (Region_List)'Img);
   Put_CPU_Time;
end December_10;
